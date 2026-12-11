import SwiftUI

struct AppTheme: Identifiable, Hashable {
    let id: Int
    let backgroundHex: String
    let accentHex: String
    let isDark: Bool

    var background: Color { Color(hex: backgroundHex) }
    var accent: Color { Color(hex: accentHex) }
    /// 옅은 보조 색 (작은 눈금, 구분선 등)
    var faint: Color { accent.opacity(0.28) }
    /// 다이얼 손잡이 색
    var knob: Color { isDark ? Color(hex: "#F2F2F2") : .white }

    static let all: [AppTheme] = [
        AppTheme(id: 0, backgroundHex: "#F7F6F8", accentHex: "#B34A3D", isDark: false),
        AppTheme(id: 1, backgroundHex: "#EFECD6", accentHex: "#1C323C", isDark: false),
        AppTheme(id: 2, backgroundHex: "#232323", accentHex: "#D9C9BB", isDark: true),
        AppTheme(id: 3, backgroundHex: "#E8D170", accentHex: "#10184A", isDark: false),
        AppTheme(id: 4, backgroundHex: "#D3D586", accentHex: "#345640", isDark: false),
        AppTheme(id: 5, backgroundHex: "#DFE2EA", accentHex: "#525869", isDark: false),
        AppTheme(id: 6, backgroundHex: "#F5ECE3", accentHex: "#7A5D56", isDark: false),
        AppTheme(id: 7, backgroundHex: "#1B1F2A", accentHex: "#8FB3D9", isDark: true)
    ]

    static func with(id: Int) -> AppTheme {
        all.first { $0.id == id } ?? all[0]
    }
}

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        var value: UInt64 = 0
        Scanner(string: s).scanHexInt64(&value)
        let r, g, b: Double
        if s.count == 6 {
            r = Double((value >> 16) & 0xFF) / 255
            g = Double((value >> 8) & 0xFF) / 255
            b = Double(value & 0xFF) / 255
        } else {
            r = 0.5; g = 0.5; b = 0.5
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }
}

// MARK: - 시간 표시 형식

enum TimeText {
    /// 남은 시간: 14:58 / 1:00:00
    static func clock(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded(.up)))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, sec) }
        return String(format: "%02d:%02d", m, sec)
    }

    /// 경과 시간(내림): 스톱워치용
    static func clockDown(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, sec) }
        return String(format: "%02d:%02d", m, sec)
    }

    /// 통계용 시:분 (01:05)
    static func hoursMinutes(_ seconds: Int) -> String {
        let m = seconds / 60
        return String(format: "%02d:%02d", m / 60, m % 60)
    }

    /// 20분 / 1시간 5분
    static func minutesLabel(_ seconds: Int) -> String {
        let m = Int((Double(seconds) / 60).rounded())
        if m >= 60 {
            let h = m / 60, r = m % 60
            return r == 0 ? "\(h)시간" : "\(h)시간 \(r)분"
        }
        return "\(m)분"
    }
}
