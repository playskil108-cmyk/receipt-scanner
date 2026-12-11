import Foundation

/// 통계 계산. "하루 시작 시간"과 "한 주의 첫째 날" 설정을 반영합니다.
struct StatsCalculator {
    var dayStartHour: Int
    var weekStartsMonday: Bool

    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "ko_KR")
        c.timeZone = .current
        c.firstWeekday = weekStartsMonday ? 2 : 1
        return c
    }

    /// 이 시각이 속한 "하루"의 시작 (예: 하루 시작이 4시면 새벽 3시는 전날)
    func dayKey(_ date: Date) -> Date {
        calendar.startOfDay(for: date.addingTimeInterval(-Double(dayStartHour) * 3600))
    }

    struct Trend {
        var today = 0, week = 0, month = 0, last7 = 0, last28 = 0
    }

    func trend(_ records: [FocusRecord], now: Date = Date()) -> Trend {
        let cal = calendar
        let today = dayKey(now)
        let weekStart = cal.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let monthStart = cal.dateInterval(of: .month, for: today)?.start ?? today
        let start7 = cal.date(byAdding: .day, value: -6, to: today) ?? today
        let start28 = cal.date(byAdding: .day, value: -27, to: today) ?? today

        var t = Trend()
        for r in records {
            let k = dayKey(r.start)
            if k == today { t.today += r.seconds }
            if k >= weekStart && k <= today { t.week += r.seconds }
            if k >= monthStart && k <= today { t.month += r.seconds }
            if k >= start7 && k <= today { t.last7 += r.seconds }
            if k >= start28 && k <= today { t.last28 += r.seconds }
        }
        return t
    }

    struct DayBar: Identifiable {
        var day: Date
        var seconds: Int
        var count: Int
        var id: Date { day }
        var minutes: Double { Double(seconds) / 60 }
    }

    /// 최근 n일 (오늘 포함), 오래된 날 → 오늘 순서
    func daily(_ records: [FocusRecord], days: Int, now: Date = Date()) -> [DayBar] {
        let cal = calendar
        let today = dayKey(now)
        var bars: [Date: DayBar] = [:]
        var order: [Date] = []
        for i in stride(from: days - 1, through: 0, by: -1) {
            if let d = cal.date(byAdding: .day, value: -i, to: today) {
                bars[d] = DayBar(day: d, seconds: 0, count: 0)
                order.append(d)
            }
        }
        for r in records {
            let k = dayKey(r.start)
            if var b = bars[k] {
                b.seconds += r.seconds
                b.count += 1
                bars[k] = b
            }
        }
        return order.compactMap { bars[$0] }
    }

    func todaySecondsByCategory(_ records: [FocusRecord], now: Date = Date()) -> [UUID: Int] {
        let today = dayKey(now)
        var result: [UUID: Int] = [:]
        for r in records where dayKey(r.start) == today {
            result[r.categoryID, default: 0] += r.seconds
        }
        return result
    }
}
