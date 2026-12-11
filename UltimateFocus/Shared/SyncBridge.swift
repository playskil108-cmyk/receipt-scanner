import Foundation
import WatchConnectivity

/// 아이폰 ↔ 애플워치 연동 (WatchConnectivity)
///  - 아이폰 → 워치: 세션 목록, 테마, 실행 중 타이머 (applicationContext)
///  - 양방향: 타이머 시작/정지 (sendMessage, 연결 안 되면 transferUserInfo 큐)
///  - 워치 → 아이폰: 끝난 집중 기록 (transferUserInfo, 전달 보장)
final class SyncBridge: NSObject, WCSessionDelegate {
    static let shared = SyncBridge()

    var onContext: ((PhoneContext) -> Void)?
    var onTimerEvent: ((TimerEvent) -> Void)?
    var onRecord: ((FocusRecord) -> Void)?
    var onReachabilityChange: ((Bool) -> Void)?

    private let encoder: JSONEncoder = {
        let e = JSONEncoder(); e.dateEncodingStrategy = .secondsSince1970; return e
    }()
    private let decoder: JSONDecoder = {
        let d = JSONDecoder(); d.dateDecodingStrategy = .secondsSince1970; return d
    }()

    private var pendingContext: [String: Any]?
    private var pendingUserInfo: [[String: Any]] = []

    private var session: WCSession? { WCSession.isSupported() ? WCSession.default : nil }

    var isReachable: Bool { session?.isReachable ?? false }

    func activate() {
        guard let s = session else { return }
        s.delegate = self
        s.activate()
    }

    private var isReady: Bool {
        guard let s = session, s.activationState == .activated else { return false }
        #if os(iOS)
        return s.isPaired && s.isWatchAppInstalled
        #else
        return true
        #endif
    }

    // MARK: 보내기

    func sendContext(_ ctx: PhoneContext) {
        guard let data = try? encoder.encode(ctx) else { return }
        let payload: [String: Any] = ["ctx": data]
        guard isReady, let s = session else { pendingContext = payload; return }
        try? s.updateApplicationContext(payload)
    }

    func sendTimerEvent(_ event: TimerEvent) {
        guard let data = try? encoder.encode(event) else { return }
        let payload: [String: Any] = ["event": data]
        guard isReady, let s = session else { enqueue(payload); return }
        if s.isReachable {
            s.sendMessage(payload, replyHandler: nil) { _ in
                s.transferUserInfo(payload)
            }
        } else {
            s.transferUserInfo(payload)
        }
    }

    func sendRecord(_ record: FocusRecord) {
        guard let data = try? encoder.encode(record) else { return }
        let payload: [String: Any] = ["record": data]
        guard isReady, let s = session else { enqueue(payload); return }
        s.transferUserInfo(payload)
    }

    private func enqueue(_ payload: [String: Any]) {
        pendingUserInfo.append(payload)
        if pendingUserInfo.count > 30 { pendingUserInfo.removeFirst(pendingUserInfo.count - 30) }
    }

    private func flushPending() {
        guard isReady, let s = session else { return }
        if let ctx = pendingContext {
            try? s.updateApplicationContext(ctx)
            pendingContext = nil
        }
        for item in pendingUserInfo { s.transferUserInfo(item) }
        pendingUserInfo.removeAll()
    }

    // MARK: 받기

    private func handle(_ dict: [String: Any]) {
        var ctx: PhoneContext?
        var event: TimerEvent?
        var record: FocusRecord?
        if let d = dict["ctx"] as? Data { ctx = try? decoder.decode(PhoneContext.self, from: d) }
        if let d = dict["event"] as? Data { event = try? decoder.decode(TimerEvent.self, from: d) }
        if let d = dict["record"] as? Data { record = try? decoder.decode(FocusRecord.self, from: d) }
        DispatchQueue.main.async {
            if let ctx { self.onContext?(ctx) }
            if let event { self.onTimerEvent?(event) }
            if let record { self.onRecord?(record) }
        }
    }

    // MARK: WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let received = session.receivedApplicationContext
        DispatchQueue.main.async {
            self.flushPending()
            if !received.isEmpty { self.handle(received) }
            self.onReachabilityChange?(session.isReachable)
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handle(applicationContext)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handle(message)
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        handle(userInfo)
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        DispatchQueue.main.async {
            self.flushPending()
            self.onReachabilityChange?(reachable)
        }
    }

    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async { self.flushPending() }
    }
    #endif
}
