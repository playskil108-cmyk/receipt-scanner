import Foundation
import SwiftUI
import UIKit

struct ReviewTarget: Identifiable {
    var id: UUID
}

/// 앱 전체 상태 + 타이머 엔진
@MainActor
final class AppModel: ObservableObject {
    @Published var data: StoredData {
        didSet { dataDidChange(from: oldValue) }
    }
    /// 다이얼을 돌리는 중일 때의 분
    @Published var dragMinutes: Int?
    /// 회고 팝업
    @Published var reviewTarget: ReviewTarget?
    @Published var watchReachable = false

    private var saveWork: DispatchWorkItem?
    private var ticker: Timer?
    private var isLoading = true
    private let bridge = SyncBridge.shared

    // MARK: 편의 속성

    var settings: AppSettings {
        get { data.settings }
        set { data.settings = newValue }
    }
    var theme: AppTheme { AppTheme.with(id: data.settings.themeID) }
    var running: RunningState? { data.running }
    var stats: StatsCalculator {
        StatsCalculator(dayStartHour: data.settings.dayStartHour, weekStartsMonday: data.settings.weekStartsMonday)
    }

    var selectedCategory: FocusCategory {
        if let id = data.selectedCategoryID, let c = data.categories.first(where: { $0.id == id }) { return c }
        return data.categories.first ?? FocusCategory(name: "집중", colorHex: "#B34A3D")
    }

    func category(_ id: UUID?) -> FocusCategory? {
        data.categories.first { $0.id == id }
    }

    /// 지금 화면에 보이는(실행 중이면 실행 중인) 세션
    var displayedCategory: FocusCategory {
        if let r = running, let c = category(r.categoryID) { return c }
        return selectedCategory
    }

    // MARK: 시작

    init() {
        data = Self.load()
        isLoading = false

        NotificationService.shared.setup()
        NotificationService.shared.requestAuthorization()

        bridge.onTimerEvent = { [weak self] e in self?.handle(event: e) }
        bridge.onRecord = { [weak self] r in self?.addRecord(r) }
        bridge.onReachabilityChange = { [weak self] ok in
            self?.watchReachable = ok
            self?.pushContext()
        }
        bridge.activate()

        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        ticker = t

        tick()
        refreshSideEffects()
        rescheduleHabits()
        pushContext()
    }

    // MARK: 저장

    private static var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ultimate-focus.json")
    }

    private static func load() -> StoredData {
        guard let d = try? Data(contentsOf: fileURL) else { return StoredData() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(StoredData.self, from: d)) ?? StoredData()
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let snapshot = data
        let work = DispatchWorkItem {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            if let d = try? encoder.encode(snapshot) {
                try? d.write(to: Self.fileURL, options: .atomic)
            }
        }
        saveWork = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func saveNow() {
        saveWork?.cancel()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let d = try? encoder.encode(data) {
            try? d.write(to: Self.fileURL, options: .atomic)
        }
    }

    private func dataDidChange(from old: StoredData) {
        guard !isLoading else { return }
        scheduleSave()

        let s = data.settings, o = old.settings
        if old.habits != data.habits || s.habitNotificationsEnabled != o.habitNotificationsEnabled
            || old.categories != data.categories || s.alarmSound != o.alarmSound {
            rescheduleHabits()
        }
        if s.ambientVolume != o.ambientVolume {
            AudioService.shared.setAmbientVolume(s.ambientVolume)
        }
        if s.ambientSound != o.ambientSound, let r = data.running, r.origin == .phone, !r.isBreak {
            AudioService.shared.startAmbient(s.ambientSound, volume: s.ambientVolume)
        }
        if s.keepScreenOn != o.keepScreenOn || old.running != data.running {
            updateIdleTimer()
        }
        if s.liveActivityEnabled != o.liveActivityEnabled || s.themeID != o.themeID {
            updateLiveActivity()
        }
        if old.categories != data.categories || old.selectedCategoryID != data.selectedCategoryID
            || s != o || old.running != data.running || old.records.count != data.records.count {
            pushContext()
        }
    }

    // MARK: 다이얼 조작

    func dialChanged(_ minutes: Int) {
        guard running == nil else { return }
        if dragMinutes != minutes { Haptics.tick(settings.hapticLevel) }
        dragMinutes = minutes
    }

    func dialReleased(_ minutes: Int) {
        guard running == nil else { return }
        dragMinutes = nil
        if minutes > 0 {
            data.lastMinutes = minutes
            startCountdown(minutes: minutes)
        }
    }

    /// 빠른 시작 시간 = 마지막으로 쓴 시간
    var quickStartMinutes: Int { min(60, max(1, data.lastMinutes)) }

    /// 0분에서 다이얼을 탭했을 때
    func zeroTap() {
        guard running == nil else { return }
        switch settings.zeroStartAction {
        case .quickStart:
            startCountdown(minutes: quickStartMinutes)
        case .stopwatch:
            startStopwatch()
        }
    }

    func startCountdown(minutes: Int) {
        let now = Date()
        var r = RunningState(categoryID: selectedCategory.id,
                             start: now,
                             end: now.addingTimeInterval(TimeInterval(minutes * 60)),
                             origin: .phone)
        if settings.pomodoroEnabled {
            r.pomodoroIndex = data.pomodoroCount + 1
        }
        begin(r)
    }

    func startStopwatch() {
        begin(RunningState(categoryID: selectedCategory.id, start: Date(), end: nil, origin: .phone))
    }

    // MARK: 타이머 엔진

    private func begin(_ r: RunningState, broadcast: Bool = true) {
        data.running = r
        Haptics.tick(settings.hapticLevel)
        if r.origin == .phone {
            scheduleAlerts(for: r)
            if !r.isBreak {
                AudioService.shared.startAmbient(settings.ambientSound, volume: settings.ambientVolume)
            } else {
                AudioService.shared.stopAmbient()
            }
        } else {
            NotificationService.shared.cancelTimer()
            AudioService.shared.stopAmbient(fade: false)
        }
        updateLiveActivity()
        if broadcast {
            bridge.sendTimerEvent(TimerEvent(kind: .started, running: r, stoppedID: nil))
        }
    }

    /// 사용자가 직접 멈춤
    func stop() {
        guard let r = data.running else { return }
        let now = Date()
        let elapsed = Int(r.elapsed(at: now))
        var created: FocusRecord?
        if !r.isBreak && elapsed >= 60 {
            let rec = FocusRecord(id: r.id, categoryID: r.categoryID, start: r.start, seconds: elapsed,
                                  plannedSeconds: r.plannedSeconds, completed: r.isStopwatch)
            addRecord(rec)
            created = rec
        }
        if r.isBreak == false && r.pomodoroIndex > 0 {
            // 집중 도중에 멈추면 뽀모도로 회차를 처음부터
            data.pomodoroCount = 0
        }
        finishCleanup()
        bridge.sendTimerEvent(TimerEvent(kind: .stopped, running: nil, stoppedID: r.id))
        if let created, settings.reviewPopupEnabled {
            reviewTarget = ReviewTarget(id: created.id)
        }
    }

    func tick() {
        let now = Date()
        var guardCount = 0
        while let r = data.running, let end = r.end, end <= now, guardCount < 10 {
            guardCount += 1
            complete(r, at: end, now: now)
        }
    }

    /// 시간이 다 됨
    private func complete(_ r: RunningState, at end: Date, now: Date) {
        let fresh = now.timeIntervalSince(end) < 10
        let appActive = UIApplication.shared.applicationState == .active

        // 워치에서 시작한 타이머: 기록은 워치가 보내줍니다.
        guard r.origin == .phone else {
            finishCleanup()
            return
        }

        var created: FocusRecord?
        if !r.isBreak {
            let rec = FocusRecord(id: r.id, categoryID: r.categoryID, start: r.start, seconds: r.plannedSeconds,
                                  plannedSeconds: r.plannedSeconds, completed: true)
            addRecord(rec)
            created = rec
        }

        if fresh && appActive {
            AudioService.shared.playAlarm(settings.alarmSound)
            Haptics.success(settings.hapticLevel)
        }

        // 뽀모도로: 집중이 끝나면 자동으로 휴식, 휴식이 끝나면 대기
        if settings.pomodoroEnabled && !r.isBreak && r.pomodoroIndex > 0 {
            data.pomodoroCount = r.pomodoroIndex
            let every = max(1, settings.pomodoroLongBreakEvery)
            let long = r.pomodoroIndex % every == 0
            let mins = long ? settings.pomodoroLongBreakMinutes : settings.pomodoroBreakMinutes
            if long { data.pomodoroCount = 0 }
            let br = RunningState(categoryID: r.categoryID, start: end,
                                  end: end.addingTimeInterval(TimeInterval(max(1, mins) * 60)),
                                  isBreak: true, origin: .phone, pomodoroIndex: r.pomodoroIndex)
            bridge.sendTimerEvent(TimerEvent(kind: .stopped, running: nil, stoppedID: r.id))
            AudioService.shared.stopAmbient()
            begin(br)
        } else {
            finishCleanup()
            bridge.sendTimerEvent(TimerEvent(kind: .stopped, running: nil, stoppedID: r.id))
        }

        if let created, fresh, appActive, settings.reviewPopupEnabled {
            reviewTarget = ReviewTarget(id: created.id)
        }
    }

    private func finishCleanup() {
        data.running = nil
        dragMinutes = nil
        NotificationService.shared.cancelTimer()
        AudioService.shared.stopAmbient()
        LiveActivityService.shared.endAll()
    }

    private func scheduleAlerts(for r: RunningState) {
        guard let end = r.end else {
            NotificationService.shared.cancelTimer()
            return
        }
        let name = category(r.categoryID)?.name ?? "집중"
        var alerts: [NotificationService.TimerAlert] = []
        if r.isBreak {
            alerts.append(.init(date: end, title: "휴식 끝", body: "다시 \(name)에 집중해 볼까요?"))
        } else if settings.pomodoroEnabled && r.pomodoroIndex > 0 {
            let every = max(1, settings.pomodoroLongBreakEvery)
            let long = r.pomodoroIndex % every == 0
            let mins = long ? settings.pomodoroLongBreakMinutes : settings.pomodoroBreakMinutes
            alerts.append(.init(date: end, title: "\(name) 완료 🎯",
                                body: "\(TimeText.minutesLabel(r.plannedSeconds)) 집중했어요. \(mins)분 쉬어요."))
            alerts.append(.init(date: end.addingTimeInterval(TimeInterval(mins * 60)),
                                title: "휴식 끝", body: "다시 \(name)에 집중해 볼까요?"))
        } else {
            alerts.append(.init(date: end, title: "\(name) 완료 🎯",
                                body: "\(TimeText.minutesLabel(r.plannedSeconds)) 집중했어요. 수고했어요!"))
        }
        NotificationService.shared.scheduleTimer(alerts, soundID: settings.alarmSound)
    }

    // MARK: 기록

    func addRecord(_ rec: FocusRecord) {
        guard !data.records.contains(where: { $0.id == rec.id }) else { return }
        var r = rec
        if settings.calendarSyncEnabled {
            r.calendarEventID = CalendarService.shared.addEvent(for: r, category: category(r.categoryID),
                                                                calendarID: settings.calendarID)
        }
        data.records.append(r)
        data.records.sort { $0.start > $1.start }
    }

    func updateRecord(_ rec: FocusRecord) {
        guard let i = data.records.firstIndex(where: { $0.id == rec.id }) else { return }
        data.records[i] = rec
    }

    func deleteRecords(ids: Set<UUID>) {
        data.records.removeAll { ids.contains($0.id) }
    }

    func record(_ id: UUID) -> FocusRecord? {
        data.records.first { $0.id == id }
    }

    /// 지금까지의 기록을 캘린더에 넣기 (categoryID == nil 이면 전체)
    func syncRecordsToCalendar(categoryID: UUID?) async -> Int {
        guard await CalendarService.shared.requestAccess() else { return 0 }
        var count = 0
        for i in data.records.indices {
            let r = data.records[i]
            if let categoryID, r.categoryID != categoryID { continue }
            if r.calendarEventID != nil { continue }
            if let id = CalendarService.shared.addEvent(for: r, category: category(r.categoryID),
                                                        calendarID: settings.calendarID) {
                data.records[i].calendarEventID = id
                count += 1
            }
        }
        return count
    }

    // MARK: 세션 관리

    func addCategory(name: String, colorHex: String) {
        let c = FocusCategory(name: name, colorHex: colorHex)
        data.categories.append(c)
        data.selectedCategoryID = c.id
    }

    func updateCategory(_ c: FocusCategory) {
        guard let i = data.categories.firstIndex(where: { $0.id == c.id }) else { return }
        data.categories[i] = c
    }

    func deleteCategory(_ id: UUID) {
        guard data.categories.count > 1 else { return }
        data.categories.removeAll { $0.id == id }
        if data.selectedCategoryID == id { data.selectedCategoryID = data.categories.first?.id }
    }

    func select(_ id: UUID) {
        guard running == nil else { return }
        data.selectedCategoryID = id
    }

    // MARK: 음악 가져오기

    func importMusic(from url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let name = url.lastPathComponent
        let dest = AudioService.musicDirectory.appendingPathComponent(name)
        try? FileManager.default.removeItem(at: dest)
        do {
            try FileManager.default.copyItem(at: url, to: dest)
            if !data.customMusic.contains(name) { data.customMusic.append(name) }
            settings.ambientSound = "file:\(name)"
        } catch {
            print("음악 가져오기 실패:", error)
        }
    }

    func deleteMusic(_ name: String) {
        try? FileManager.default.removeItem(at: AudioService.musicDirectory.appendingPathComponent(name))
        data.customMusic.removeAll { $0 == name }
        if settings.ambientSound == "file:\(name)" { settings.ambientSound = "none" }
    }

    // MARK: 워치 연동

    private func handle(event: TimerEvent) {
        switch event.kind {
        case .started:
            guard let r = event.running else { return }
            if let end = r.end, end <= Date() { return }        // 이미 끝난 오래된 메시지
            if data.running?.id == r.id { return }
            if r.origin == .phone { return }                     // 내가 보낸 것
            begin(r, broadcast: false)
        case .stopped:
            guard let id = event.stoppedID, data.running?.id == id else { return }
            finishCleanup()
        }
    }

    func pushContext() {
        let ctx = PhoneContext(
            categories: data.categories,
            selectedCategoryID: selectedCategory.id,
            themeID: settings.themeID,
            clockwise: settings.timerClockwise,
            hapticStrong: settings.hapticLevel == .strong,
            pomodoroEnabled: settings.pomodoroEnabled,
            pomodoroBreakMinutes: settings.pomodoroBreakMinutes,
            pomodoroLongBreakMinutes: settings.pomodoroLongBreakMinutes,
            pomodoroLongBreakEvery: settings.pomodoroLongBreakEvery,
            running: data.running,
            todaySecondsByCategory: stats.todaySecondsByCategory(data.records),
            updatedAt: Date()
        )
        bridge.sendContext(ctx)
    }

    // MARK: 기타

    func rescheduleHabits() {
        NotificationService.shared.rescheduleHabits(data.habits, categories: data.categories,
                                                    enabled: settings.habitNotificationsEnabled,
                                                    soundID: settings.alarmSound)
    }

    private func updateIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = settings.keepScreenOn && data.running != nil
    }

    private func updateLiveActivity() {
        guard settings.liveActivityEnabled, let r = data.running else {
            LiveActivityService.shared.endAll()
            return
        }
        LiveActivityService.shared.show(running: r, category: category(r.categoryID), theme: theme)
    }

    /// 앱이 다시 앞으로 왔을 때
    func refreshSideEffects() {
        tick()
        updateIdleTimer()
        updateLiveActivity()
        if let r = data.running, r.origin == .phone, !r.isBreak {
            AudioService.shared.startAmbient(settings.ambientSound, volume: settings.ambientVolume)
        }
    }
}
