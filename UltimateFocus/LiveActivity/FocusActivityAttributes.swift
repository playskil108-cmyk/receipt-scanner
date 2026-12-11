import ActivityKit
import Foundation

/// 잠금화면 / 다이내믹 아일랜드 "실시간 현황"에 쓰는 데이터
struct FocusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var categoryName: String
        var colorHex: String
        var start: Date
        /// nil 이면 누적 타이머
        var end: Date?
        var isBreak: Bool
    }

    var themeAccentHex: String
    var themeBackgroundHex: String
}
