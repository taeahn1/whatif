import Foundation

/// Reads Korean date and time phrases ("다음 주 수요일까지", "12/30 오후 5시", "내일 아침 7시 반").
/// It only suggests; nothing is applied until the person confirms.
enum DateParser {
    struct Hit: Equatable { var date: Date; var hasTime: Bool }

    private static let weekdays: [Character: Int] = ["일": 1, "월": 2, "화": 3, "수": 4, "목": 5, "금": 6, "토": 7]

    private static func match(_ pattern: String, _ s: String) -> [String?]? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        return (0..<m.numberOfRanges).map { i in
            let r = m.range(at: i)
            guard r.location != NSNotFound, let rr = Range(r, in: s) else { return nil }
            return String(s[rr])
        }
    }

    static func parse(_ text: String, now: Date = Date()) -> Hit? {
        let cal = Day.cal
        let s = text
        let today = Day.start(now)
        var day: Date?

        if let m = match("(다다음|다음|담|이번|이)\\s*주\\s*([월화수목금토일])(?:요일)?", s), let w = m[2]?.first, let wd = weekdays[w] {
            let weekStart = cal.dateInterval(of: .weekOfYear, for: today)!.start
            let shift = ["다다음": 14, "다음": 7, "담": 7][m[1] ?? ""] ?? 0
            let offset = (wd + 5) % 7
            day = Day.add(shift + offset, weekStart)
        } else if let m = match("(\\d{1,2})\\s*월\\s*(\\d{1,2})\\s*일", s), let mo = Int(m[1]!), let d = Int(m[2]!) {
            day = upcoming(month: mo, day: d, today: today)
        } else if let m = match("(?<![\\d:])(\\d{1,2})\\s*[/.]\\s*(\\d{1,2})(?![\\d:])", s), let mo = Int(m[1]!), let d = Int(m[2]!) {
            day = upcoming(month: mo, day: d, today: today)
        } else if s.contains("글피") {
            day = Day.add(3, today)
        } else if s.contains("모레") {
            day = Day.add(2, today)
        } else if s.contains("내일") {
            day = Day.add(1, today)
        } else if s.contains("오늘") || s.contains("오늘밤") {
            day = today
        } else if s.contains("주말") {
            let weekStart = cal.dateInterval(of: .weekOfYear, for: today)!.start
            let sat = Day.add(5, weekStart)
            day = sat < today ? Day.add(7, sat) : sat
        } else if let m = match("([월화수목금토일])요일", s), let w = m[1]?.first, let wd = weekdays[w] {
            let cur = cal.component(.weekday, from: today)
            day = Day.add((wd - cur + 7) % 7, today)
        } else if let m = match("(?<![\\d/.])(\\d{1,2})\\s*일(?!\\s*(동안|간|째|씩))", s), let d = Int(m[1]!), (1...31).contains(d) {
            var c = cal.dateComponents([.year, .month], from: today)
            c.day = d
            if let cand = cal.date(from: c) {
                day = cand < today ? cal.date(byAdding: .month, value: 1, to: cand) : cand
            }
        }

        var minutes: Int?
        var midnight = false
        if let m = match("(오전|오후|아침|저녁|밤|낮|새벽)?\\s*(\\d{1,2})\\s*시\\s*(?:(\\d{1,2})\\s*분|(반))?", s), var h = Int(m[2]!), h <= 24 {
            let mark = m[1] ?? ""
            let mm = m[3].flatMap { Int($0) } ?? (m[4] != nil ? 30 : 0)
            if ["오후", "저녁", "밤"].contains(mark), h < 12 { h += 12 }
            else if mark == "낮", h < 6 { h += 12 }
            else if mark.isEmpty, (1...7).contains(h) { h += 12 }
            else if (mark.isEmpty || mark == "밤"), h == 12, cal.component(.hour, from: now) >= 13 { h = 0; midnight = true }
            if h == 24 { h = 0 }
            minutes = h * 60 + min(mm, 59)
        } else if let m = match("(?<!\\d)(\\d{1,2}):(\\d{2})(?!\\d)", s), let h = Int(m[1]!), let mm = Int(m[2]!), h < 24, mm < 60 {
            minutes = h * 60 + mm
        }

        if day == nil && minutes == nil { return nil }
        var base = day ?? today
        if midnight, Day.key(base) == Day.key(today) { base = Day.add(1, today) }
        if let mins = minutes {
            var d = cal.date(bySettingHour: mins / 60, minute: mins % 60, second: 0, of: base)!
            if day == nil && !midnight && d < now { d = Day.add(1, d) }
            base = d
            return Hit(date: base, hasTime: true)
        }
        return Hit(date: base, hasTime: false)
    }

    private static func upcoming(month: Int, day: Int, today: Date) -> Date? {
        guard (1...12).contains(month), (1...31).contains(day) else { return nil }
        let cal = Day.cal
        var c = cal.dateComponents([.year], from: today)
        c.month = month; c.day = day
        guard let d = cal.date(from: c) else { return nil }
        return d < today ? cal.date(byAdding: .year, value: 1, to: d) : d
    }
}
