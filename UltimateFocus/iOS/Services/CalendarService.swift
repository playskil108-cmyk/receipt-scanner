import EventKit
import Foundation

/// 집중 기록을 캘린더 일정으로 남깁니다.
@MainActor
final class CalendarService {
    static let shared = CalendarService()
    let store = EKEventStore()

    var hasAccess: Bool {
        EKEventStore.authorizationStatus(for: .event) == .fullAccess
    }

    func requestAccess() async -> Bool {
        if hasAccess { return true }
        do {
            return try await store.requestFullAccessToEvents()
        } catch {
            return false
        }
    }

    func writableCalendars() -> [EKCalendar] {
        guard hasAccess else { return [] }
        return store.calendars(for: .event).filter { $0.allowsContentModifications }
    }

    func calendar(id: String?) -> EKCalendar? {
        guard hasAccess else { return nil }
        if let id, let c = store.calendar(withIdentifier: id) { return c }
        return store.defaultCalendarForNewEvents
    }

    /// 일정을 만들고 eventIdentifier 를 돌려줍니다. 이미 있으면 그대로 둡니다.
    func addEvent(for record: FocusRecord, category: FocusCategory?, calendarID: String?) -> String? {
        guard hasAccess, let cal = calendar(id: calendarID) else { return nil }
        if let existing = record.calendarEventID, store.event(withIdentifier: existing) != nil {
            return existing
        }
        let e = EKEvent(eventStore: store)
        e.calendar = cal
        e.title = "🎯 \(category?.name ?? "집중")"
        e.startDate = record.start
        e.endDate = record.end
        var notes = "얼티밋 포커스 · \(TimeText.minutesLabel(record.seconds))"
        if !record.note.isEmpty { notes += "\n\n\(record.note)" }
        e.notes = notes
        do {
            try store.save(e, span: .thisEvent)
            return e.eventIdentifier
        } catch {
            return nil
        }
    }
}
