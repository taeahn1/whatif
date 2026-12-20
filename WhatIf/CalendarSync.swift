import EventKit
import Foundation

/// Reads the phone's calendars (Google calendars included, once the account is added in iOS Settings).
/// Events whose title ends in "내약속" become a promise to myself; ending in "약속", a promise to others.
enum CalendarSync {
    static let events = EKEventStore()

    struct Found {
        var id: String
        var text: String
        var kind: Kind
        var start: Date
        var allDay: Bool
    }

    static var authorized: Bool {
        EKEventStore.authorizationStatus(for: .event) == .fullAccess
    }

    static func request(_ done: @escaping (Bool) -> Void) {
        events.requestFullAccessToEvents { ok, _ in
            DispatchQueue.main.async { done(ok) }
        }
    }

    static func classify(_ title: String) -> (String, Kind)? {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let kind: Kind
        let suffix: String
        if t.hasSuffix("내약속") { kind = .once; suffix = "내약속" }
        else if t.hasSuffix("내 약속") { kind = .once; suffix = "내 약속" }
        else if t.hasSuffix("약속") { kind = .others; suffix = "약속" }
        else { return nil }
        var text = String(t.dropLast(suffix.count))
        text = text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
        return (text.isEmpty ? t : text, kind)
    }

    static func scan(from: Date) -> [Found] {
        guard authorized else { return [] }
        let to = Day.add(30, from)
        let predicate = events.predicateForEvents(withStart: from, end: to, calendars: nil)
        return events.events(matching: predicate).compactMap { e in
            guard let title = e.title, let (text, kind) = classify(title) else { return nil }
            let base = e.eventIdentifier ?? e.calendarItemIdentifier
            let id = "\(base)|\(Day.key(e.startDate))"
            return Found(id: id, text: text, kind: kind, start: e.startDate, allDay: e.isAllDay)
        }
    }
}
