import Foundation

enum Kind: String, Codable, CaseIterable, Identifiable {
    case routine, once, others
    var id: String { rawValue }
    var defaultTitle: String {
        switch self {
        case .routine: return "나와의 약속 (루틴)"
        case .once: return "나와의 약속 (이벤트)"
        case .others: return "타인과의 약속"
        }
    }
    var short: String {
        switch self {
        case .routine: return "루틴"
        case .once: return "이벤트"
        case .others: return "타인"
        }
    }
}

struct Pledge: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var kind: Kind
    var due: Date?
    var hasTime: Bool = false
    var created: Date = Date()
    var closed: Bool = false          // once/others: kept or withdrawn
    var keptDays: [String] = []        // routine: days kept
    var settledDays: [String] = []     // routine: missed days already settled
    var lastAsked: String? = nil       // others without due: last day we asked
    var retired: Bool = false          // routine withdrawn for good
    var eventID: String? = nil         // came from a calendar event
}

enum Outcome: String, Codable { case kept, withdrawn }

struct LogEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var pledgeID: UUID
    var day: String
    var text: String
    var kind: Kind
    var outcome: Outcome
    var reason: String? = nil
    var at: Date = Date()
}

struct Settings: Codable, Equatable {
    var morning: Int = 7 * 60 + 30
    var night: Int = 22 * 60
    var titles: [String: String] = [:]
    var onboarded: Bool = false
    var calendar: Bool? = nil
    var erasedEvents: [String]? = nil   // calendar events erased here never come back
}

/// Something from the past that still needs an answer.
struct Pending: Identifiable, Equatable {
    enum Why: Equatable { case missed, undated }
    var pledge: Pledge
    var day: String          // for routines: the missed day
    var why: Why
    var days: [String] = []
    var id: String { pledge.id.uuidString + day }
}

enum Day {
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "ko_KR")
        c.firstWeekday = 2
        return c
    }()
    private static let f: DateFormatter = {
        let f = DateFormatter()
        f.calendar = cal
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static func key(_ d: Date) -> String { f.string(from: d) }
    /// A day ends at 5 a.m., not midnight: bedtimes vary, so the night still belongs to the day before.
    static let rolloverHours = 5
    static func logical(_ d: Date) -> Date { start(d.addingTimeInterval(-Double(rolloverHours) * 3600)) }
    static func endOf(_ day: Date) -> Date { add(1, start(day)).addingTimeInterval(Double(rolloverHours) * 3600) }
    static func date(_ k: String) -> Date { f.date(from: k) ?? Date() }
    static func start(_ d: Date) -> Date { cal.startOfDay(for: d) }
    static func add(_ n: Int, _ d: Date) -> Date { cal.date(byAdding: .day, value: n, to: d)! }
    static func diff(_ a: Date, _ b: Date) -> Int {
        cal.dateComponents([.day], from: start(a), to: start(b)).day ?? 0
    }

    static func label(_ d: Date, hasTime: Bool, now: Date = Date()) -> String {
        let n = diff(now, d)
        let w = ["일", "월", "화", "수", "목", "금", "토"][cal.component(.weekday, from: d) - 1]
        var s: String
        switch n {
        case 0: s = "오늘"
        case 1: s = "내일"
        case 2: s = "모레"
        default:
            let c = cal.dateComponents([.month, .day], from: d)
            s = "\(c.month!)/\(c.day!) (\(w))"
        }
        if hasTime { s += " " + time(d) }
        return s
    }

    static func time(_ d: Date) -> String {
        let c = cal.dateComponents([.hour, .minute], from: d)
        return clock(c.hour! * 60 + c.minute!)
    }

    static func clock(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return m == 0 ? "밤 12시" : "밤 12시 \(m)분" }
        let ap = h < 12 ? "오전" : "오후"
        let hh = h % 12 == 0 ? 12 : h % 12
        return m == 0 ? "\(ap) \(hh)시" : "\(ap) \(hh)시 \(m)분"
    }

    static func remaining(_ seconds: TimeInterval) -> String {
        let m = max(1, Int(seconds / 60))
        if m < 60 { return "\(m)분 남음" }
        return m % 60 == 0 ? "\(m / 60)시간 남음" : "\(m / 60)시간 \(m % 60)분 남음"
    }

    static func long(_ k: String) -> String {
        let d = date(k)
        let c = cal.dateComponents([.month, .day, .weekday], from: d)
        let w = ["일", "월", "화", "수", "목", "금", "토"][c.weekday! - 1]
        return "\(c.month!)월 \(c.day!)일 \(w)요일"
    }
}
