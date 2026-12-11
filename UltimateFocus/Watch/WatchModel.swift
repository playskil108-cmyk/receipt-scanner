import Foundation
import SwiftUI
import UserNotifications
import WatchKit

/// 워치 앱 상태 + 타이머
@MainActor
final class WatchModel: ObservableObject {
    @Published private(set) var context: PhoneContext?
    @Published var selectedCategoryID: UUID? { didSet { persist() } }
    @Published private(set) var running: RunningState? { didSet { persist() } }
    @Published var crownMinutes: Double = 25
    @Published var finishedBanner: String?
    @Published var phoneReachable = false

    private var localRecords: [FocusRecord] = []
    private var pomodoroCount = 0
    private var ticker: Timer?
    private let bridge = SyncBridge.shared
    private let runtime = RuntimeSessionKeeper()
    private let defaults = UserDefaults.standard

    // MARK: 편의

    var theme: AppTheme { AppTheme.with(id: context?.themeID ?? 0) }
    var clockwise: Bool { context?.clockwise ?? true }
    var categories: [FocusCategory] { context?.categories ?? FocusCategory.defaults }

    var selectedCategory: FocusCategory {
        let id = selectedCategoryID ?? context?.selectedCategoryID
        return categories.first { $0.id == id } ?? categories.first ?? FocusCategory(name: "집중", colorHex: "#B34A3D")
    }

    var displayedCategory: FocusCategory {
        if let r = running, let c = categories.first(where: { $0.id == r.categoryID }) { return c }
        return selectedCategory
    }

    func todaySeconds(for id: UUID?) -> Int {
        let fromPhone: Int
        if let id { fromPhone = context?.todaySecondsByCategory[id] ?? 0 }
        else { fromPhone = context?.todaySecondsByCategory.values.reduce(0, +) ?? 0 }
        let since = context?.updatedAt ?? .distantPast
        let local = localRecords
            .filter { $0.end > since && Calendar.current.isDateInToday($0.start) && (id == nil || $0.categoryID == id) }
            .reduce(0) { $0 + $1.seconds }
        return fromPhone + local
    }

    // MARK: 시작

    init() {
        restore()
        bridge.onContext = { [weak self] ctx in self?.apply(context: ctx) }
        bridge.onTimerEvent = { [weak self] e in self?.handle(event: e) }
        bridge.onReachabilityChange = { [weak self] ok in self?.phoneReachable = ok }
        bridge.activate()

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }

        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        ticker = t
        tick()
    }

    private func restore() {
        let dec = JSONDecoder()
        if let d = defaults.data(forKey: "ctx"), let c = try? dec.decode(PhoneContext.self, from: d) { context = c }
        if let d = defaults.data(forKey: "running"), let r = try? dec.decode(RunningState.self, from: d) { running = r }
        if let s = defaults.string(forKey: "selected") { selectedCategoryID = UUID(uuidString: s) }
        let m = defaults.double(forKey: "minutes")
        crownMinutes = m > 0 ? m : 25
    }

    private func persist() {
        let enc = JSONEncoder()
        if let context, let d = try? enc.encode(context) { defaults.set(d, forKey: "ctx") }
        if let running, let d = try? enc.encode(running) { defaults.set(d, forKey: "running") }
        else { defaults.removeObject(forKey: "running") }
        defaults.set(selectedCategoryID?.uuidString, forKey: "selected")
    }

    // MARK: 아이폰에서 온 것

    private func apply(context ctx: PhoneContext) {
        context = ctx
        if let sel = selectedCategoryID, !ctx.categories.contains(where: { $0.id == sel }) {
            selectedCategoryID = nil
        }
        // 아이폰이 알려준 실행 상태 반영
        if let r = ctx.running {
            if r.origin == .phone, running?.id != r.id, r.end.map({ $0 > Date() }) ?? true {
                adopt(r)
            }
        } else if let mine = running, mine.origin == .phone {
            // 아이폰에서 시작한 타이머가 거기서 끝남
            clearRunning()
        }
        persist()
    }

    private func handle(event: TimerEvent) {
        switch event.kind {
        case .started:
            guard let r = event.running, r.origin == .phone, running?.id != r.id else { return }
            if let end = r.end, end <= Date() { return }
            adopt(r)
        case .stopped:
            guard let id = event.stoppedID, running?.id == id else { return }
            clearRunning()
        }
    }

    /// 아이폰에서 돌아가는 타이머를 워치에도 표시
    private func adopt(_ r: RunningState) {
        cancelNotifications()
        running = r
        runtime.start()
    }

    // MARK: 조작

    func start() {
        guard running == nil else { return }
        let minutes = Int(crownMinutes.rounded())
        defaults.set(Double(minutes), forKey: "minutes")
        let now = Date()
        var r = RunningState(categoryID: selectedCategory.id, start: now,
                             end: minutes > 0 ? now.addingTimeInterval(TimeInterval(minutes * 60)) : nil,
                             origin: .watch)
        if context?.pomodoroEnabled == true && minutes > 0 { r.pomodoroIndex = pomodoroCount + 1 }
        begin(r)
    }

    private func begin(_ r: RunningState) {
        running = r
        WKInterfaceDevice.current().play(.start)
        scheduleNotification(for: r)
        runtime.start()
        bridge.sendTimerEvent(TimerEvent(kind: .started, running: r, stoppedID: nil))
    }

    func stop() {
        guard let r = running else { return }
        let elapsed = Int(r.elapsed(at: Date()))
        if !r.isBreak && elapsed >= 60 {
            let rec = FocusRecord(id: r.id, categoryID: r.categoryID, start: r.start, seconds: elapsed,
                                  plannedSeconds: r.plannedSeconds, completed: r.isStopwatch)
            saveRecord(rec)
            showBanner("\(TimeText.minutesLabel(elapsed)) 기록했어요")
        }
        if !r.isBreak { pomodoroCount = 0 }
        WKInterfaceDevice.current().play(.stop)
        clearRunning()
        bridge.sendTimerEvent(TimerEvent(kind: .stopped, running: nil, stoppedID: r.id))
    }

    func tick() {
        let now = Date()
        var n = 0
        while let r = running, let end = r.end, end <= now, n < 10 {
            n += 1
            complete(r, at: end, now: now)
        }
    }

    private func complete(_ r: RunningState, at end: Date, now: Date) {
        let fresh = now.timeIntervalSince(end) < 10
        if fresh && WKApplication.shared().applicationState == .active {
            let strong = context?.hapticStrong ?? true
            WKInterfaceDevice.current().play(.success)
            if strong {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { WKInterfaceDevice.current().play(.notification) }
            }
        }

        guard r.origin == .watch else {
            // 아이폰이 기록합니다.
            clearRunning()
            if !r.isBreak { showBanner("집중 완료 🎯") }
            return
        }

        if !r.isBreak {
            saveRecord(FocusRecord(id: r.id, categoryID: r.categoryID, start: r.start, seconds: r.plannedSeconds,
                                   plannedSeconds: r.plannedSeconds, completed: true))
            showBanner("\(TimeText.minutesLabel(r.plannedSeconds)) 집중 완료 🎯")
        } else {
            showBanner("휴식 끝! 다시 집중해 볼까요?")
        }
        bridge.sendTimerEvent(TimerEvent(kind: .stopped, running: nil, stoppedID: r.id))

        if let ctx = context, ctx.pomodoroEnabled, !r.isBreak, r.pomodoroIndex > 0 {
            pomodoroCount = r.pomodoroIndex
            let every = max(1, ctx.pomodoroLongBreakEvery)
            let long = r.pomodoroIndex % every == 0
            if long { pomodoroCount = 0 }
            let mins = max(1, long ? ctx.pomodoroLongBreakMinutes : ctx.pomodoroBreakMinutes)
            let br = RunningState(categoryID: r.categoryID, start: end,
                                  end: end.addingTimeInterval(TimeInterval(mins * 60)),
                                  isBreak: true, origin: .watch, pomodoroIndex: r.pomodoroIndex)
            begin(br)
        } else {
            clearRunning()
        }
    }

    private func clearRunning() {
        running = nil
        cancelNotifications()
        runtime.stop()
    }

    private func saveRecord(_ rec: FocusRecord) {
        localRecords.append(rec)
        localRecords = localRecords.filter { $0.start > Date().addingTimeInterval(-86400 * 2) }
        bridge.sendRecord(rec)
    }

    private func showBanner(_ text: String) {
        finishedBanner = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            if self?.finishedBanner == text { self?.finishedBanner = nil }
        }
    }

    // MARK: 알림 (앱이 꺼져 있어도 손목 진동)

    private func scheduleNotification(for r: RunningState) {
        cancelNotifications()
        guard let end = r.end else { return }
        let content = UNMutableNotificationContent()
        let name = categories.first { $0.id == r.categoryID }?.name ?? "집중"
        content.title = r.isBreak ? "휴식 끝" : "\(name) 완료 🎯"
        content.body = r.isBreak ? "다시 집중해 볼까요?" : "\(TimeText.minutesLabel(r.plannedSeconds)) 집중했어요."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, end.timeIntervalSinceNow), repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "watch-timer", content: content, trigger: trigger))
    }

    private func cancelNotifications() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["watch-timer"])
    }
}

/// 타이머가 도는 동안 손목을 내려도 앱이 살아 있도록 (마음챙김 세션, 최대 1시간)
final class RuntimeSessionKeeper: NSObject, WKExtendedRuntimeSessionDelegate {
    private var session: WKExtendedRuntimeSession?

    func start() {
        if let s = session, s.state == .running || s.state == .scheduled { return }
        let s = WKExtendedRuntimeSession()
        s.delegate = self
        s.start()
        session = s
    }

    func stop() {
        if let s = session, s.state == .running { s.invalidate() }
        session = nil
    }

    func extendedRuntimeSession(_ extendedRuntimeSession: WKExtendedRuntimeSession,
                                didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason,
                                error: Error?) {
        if session === extendedRuntimeSession { session = nil }
    }

    func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}
}
