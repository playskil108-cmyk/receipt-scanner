import Foundation

enum ZeroStartAction: String, Codable, CaseIterable, Identifiable {
    case quickStart, stopwatch
    var id: String { rawValue }
    var title: String { self == .quickStart ? "빠른 시작" : "누적 타이머" }
}

enum HapticLevel: String, Codable, CaseIterable, Identifiable {
    case off, normal, strong
    var id: String { rawValue }
    var title: String {
        switch self {
        case .off: return "끄기"
        case .normal: return "보통"
        case .strong: return "강함"
        }
    }
}

struct AlarmSound: Identifiable, Hashable {
    let id: String      // 파일 이름 (확장자 제외)
    let title: String

    static let all: [AlarmSound] = [
        AlarmSound(id: "alarm_bell_clear", title: "맑은 종소리"),
        AlarmSound(id: "alarm_bell_warm", title: "따뜻한 종소리"),
        AlarmSound(id: "alarm_bell_crisp", title: "선명한 종소리"),
        AlarmSound(id: "alarm_piano_soft", title: "부드러운 피아노"),
        AlarmSound(id: "alarm_glass_clear", title: "선명한 유리"),
        AlarmSound(id: "alarm_glass_soft", title: "은은한 유리"),
        AlarmSound(id: "alarm_glass_sparkle", title: "반짝이는 유리"),
        AlarmSound(id: "alarm_marimba", title: "마림바"),
        AlarmSound(id: "none", title: "무음 (진동만)")
    ]
}

struct AmbientSound: Identifiable, Hashable {
    let id: String
    let title: String

    static let none = AmbientSound(id: "none", title: "음소거")
    static let builtIn: [AmbientSound] = [
        none,
        AmbientSound(id: "amb_forest", title: "밤의 숲"),
        AmbientSound(id: "amb_waves", title: "해안가"),
        AmbientSound(id: "amb_stream", title: "작은 개울가"),
        AmbientSound(id: "amb_rain", title: "비오는 날"),
        AmbientSound(id: "amb_fire", title: "벽난로 앞에서")
    ]
}

/// 습관 알림
struct Habit: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var hour: Int
    var minute: Int
    /// 1 = 일요일 ... 7 = 토요일
    var weekdays: [Int]
    var categoryID: UUID?
    var enabled: Bool = true
}

struct AppSettings: Codable, Equatable {
    var themeID = 0
    var alarmSound = "alarm_bell_clear"
    var ambientSound = "none"
    var ambientVolume: Double = 0.7
    var timerClockwise = true
    var hideTextWhileRunning = false
    var zeroStartAction: ZeroStartAction = .quickStart
    var quickStartMinutes = 25
    var largeNumbers = false
    var hapticLevel: HapticLevel = .strong
    var habitNotificationsEnabled = true
    var pomodoroEnabled = false
    var pomodoroBreakMinutes = 5
    var pomodoroLongBreakMinutes = 15
    var pomodoroLongBreakEvery = 4
    var calendarSyncEnabled = false
    var calendarID: String? = nil
    var liveActivityEnabled = true
    var reviewPopupEnabled = true
    var keepScreenOn = false
    var hideStatusBar = false
    var dayStartHour = 0
    var weekStartsMonday = false

    init() {}

    // 앱을 업데이트하면서 항목이 늘어나도 예전 저장 파일을 그대로 읽을 수 있게 하나씩 읽습니다.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        func v<T: Decodable>(_ key: CodingKeys, _ def: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? def
        }
        themeID = v(.themeID, d.themeID)
        alarmSound = v(.alarmSound, d.alarmSound)
        ambientSound = v(.ambientSound, d.ambientSound)
        ambientVolume = v(.ambientVolume, d.ambientVolume)
        timerClockwise = v(.timerClockwise, d.timerClockwise)
        hideTextWhileRunning = v(.hideTextWhileRunning, d.hideTextWhileRunning)
        zeroStartAction = v(.zeroStartAction, d.zeroStartAction)
        quickStartMinutes = v(.quickStartMinutes, d.quickStartMinutes)
        largeNumbers = v(.largeNumbers, d.largeNumbers)
        hapticLevel = v(.hapticLevel, d.hapticLevel)
        habitNotificationsEnabled = v(.habitNotificationsEnabled, d.habitNotificationsEnabled)
        pomodoroEnabled = v(.pomodoroEnabled, d.pomodoroEnabled)
        pomodoroBreakMinutes = v(.pomodoroBreakMinutes, d.pomodoroBreakMinutes)
        pomodoroLongBreakMinutes = v(.pomodoroLongBreakMinutes, d.pomodoroLongBreakMinutes)
        pomodoroLongBreakEvery = v(.pomodoroLongBreakEvery, d.pomodoroLongBreakEvery)
        calendarSyncEnabled = v(.calendarSyncEnabled, d.calendarSyncEnabled)
        calendarID = v(.calendarID, d.calendarID)
        liveActivityEnabled = v(.liveActivityEnabled, d.liveActivityEnabled)
        reviewPopupEnabled = v(.reviewPopupEnabled, d.reviewPopupEnabled)
        keepScreenOn = v(.keepScreenOn, d.keepScreenOn)
        hideStatusBar = v(.hideStatusBar, d.hideStatusBar)
        dayStartHour = v(.dayStartHour, d.dayStartHour)
        weekStartsMonday = v(.weekStartsMonday, d.weekStartsMonday)
    }
}

/// 디스크에 저장하는 전체 데이터
struct StoredData: Codable {
    var categories: [FocusCategory] = FocusCategory.defaults
    var selectedCategoryID: UUID?
    var records: [FocusRecord] = []
    var habits: [Habit] = []
    var settings = AppSettings()
    var running: RunningState?
    var lastMinutes = 25
    var pomodoroCount = 0
    var customMusic: [String] = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = StoredData()
        categories = (try? c.decodeIfPresent([FocusCategory].self, forKey: .categories)) ?? d.categories
        selectedCategoryID = try? c.decodeIfPresent(UUID.self, forKey: .selectedCategoryID)
        records = (try? c.decodeIfPresent([FocusRecord].self, forKey: .records)) ?? []
        habits = (try? c.decodeIfPresent([Habit].self, forKey: .habits)) ?? []
        settings = (try? c.decodeIfPresent(AppSettings.self, forKey: .settings)) ?? AppSettings()
        running = try? c.decodeIfPresent(RunningState.self, forKey: .running)
        lastMinutes = (try? c.decodeIfPresent(Int.self, forKey: .lastMinutes)) ?? 25
        pomodoroCount = (try? c.decodeIfPresent(Int.self, forKey: .pomodoroCount)) ?? 0
        customMusic = (try? c.decodeIfPresent([String].self, forKey: .customMusic)) ?? []
    }
}
