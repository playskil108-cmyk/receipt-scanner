import Foundation

/// 집중 "세션" 종류 (예: 묵상, 공부, 독서)
struct FocusCategory: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var colorHex: String

    static let palette: [String] = [
        "#86B3DA", "#B34A3D", "#E2A04A", "#7FB77E", "#9C7BC9",
        "#E58FA6", "#5FA8A0", "#C9B458", "#6E7894", "#D46A3C"
    ]

    static let defaults: [FocusCategory] = [
        FocusCategory(name: "묵상", colorHex: "#86B3DA"),
        FocusCategory(name: "공부", colorHex: "#E2A04A"),
        FocusCategory(name: "독서", colorHex: "#7FB77E")
    ]
}

/// 끝난 집중 기록 한 건
struct FocusRecord: Identifiable, Codable, Hashable {
    /// 타이머(RunningState)의 id와 같습니다. 아이폰·워치 양쪽에서 같은 기록이 와도 중복 저장되지 않습니다.
    var id: UUID
    var categoryID: UUID
    var start: Date
    /// 실제로 집중한 초
    var seconds: Int
    /// 처음 설정한 시간(초). 누적 타이머(스톱워치)면 0
    var plannedSeconds: Int
    var completed: Bool
    var note: String = ""
    /// 0 = 없음, 1...5
    var rating: Int = 0
    var calendarEventID: String? = nil

    var end: Date { start.addingTimeInterval(TimeInterval(seconds)) }
}

/// 지금 돌아가는 타이머 상태. 아이폰↔워치로 그대로 주고받습니다.
struct RunningState: Codable, Equatable, Identifiable {
    enum Origin: String, Codable { case phone, watch }

    var id: UUID = UUID()
    var categoryID: UUID
    var start: Date
    /// nil 이면 누적 타이머(위로 세는 스톱워치)
    var end: Date?
    var isBreak: Bool = false
    var origin: Origin
    /// 뽀모도로: 이번 집중이 몇 번째인지 (1부터)
    var pomodoroIndex: Int = 0

    var isStopwatch: Bool { end == nil }
    var plannedSeconds: Int {
        guard let end else { return 0 }
        return Int(end.timeIntervalSince(start).rounded())
    }

    func remaining(at now: Date) -> TimeInterval {
        guard let end else { return 0 }
        return max(0, end.timeIntervalSince(now))
    }

    func elapsed(at now: Date) -> TimeInterval {
        let e = now.timeIntervalSince(start)
        if let end { return min(max(0, e), end.timeIntervalSince(start)) }
        return max(0, e)
    }

    /// 다이얼에 그릴 분(0...60)
    func dialMinutes(at now: Date) -> Double {
        if isStopwatch {
            let m = elapsed(at: now) / 60
            return m.truncatingRemainder(dividingBy: 60)
        }
        return min(60, remaining(at: now) / 60)
    }
}

/// 아이폰 → 워치로 보내는 설정/상태 묶음
struct PhoneContext: Codable, Equatable {
    var categories: [FocusCategory]
    var selectedCategoryID: UUID?
    var themeID: Int
    var clockwise: Bool
    var hapticStrong: Bool
    var pomodoroEnabled: Bool
    var pomodoroBreakMinutes: Int
    var pomodoroLongBreakMinutes: Int
    var pomodoroLongBreakEvery: Int
    var running: RunningState?
    /// 오늘 집중한 총 초 (카테고리별)
    var todaySecondsByCategory: [UUID: Int]
    var updatedAt: Date
}

/// 타이머 시작/정지 알림
struct TimerEvent: Codable {
    enum Kind: String, Codable { case started, stopped }
    var kind: Kind
    var running: RunningState?
    var stoppedID: UUID?
}
