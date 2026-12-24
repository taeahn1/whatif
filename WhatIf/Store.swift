import Foundation
import SwiftUI

@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published private(set) var pledges: [Pledge] = []
    @Published private(set) var log: [LogEntry] = []
    @Published var settings = Settings() { didSet { if !loading { save(); Notifier.reschedule(self) } } }
    @Published var today: String = Day.key(Day.logical(Date()))

    private struct Disk: Codable { var pledges: [Pledge]; var log: [LogEntry]; var settings: Settings }
    private let url: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("whatif.json")
    }()
    private var loading = false

    init() {
        loading = true
        if ProcessInfo.processInfo.arguments.contains("-demo") {
            seedDemo()
        } else if let data = try? Data(contentsOf: url),
                  let d = try? JSONDecoder().decode(Disk.self, from: data) {
            pledges = d.pledges; log = d.log; settings = d.settings
        }
        loading = false
    }

    private func save() {
        guard !loading else { return }
        let d = Disk(pledges: pledges, log: log, settings: settings)
        if let data = try? JSONEncoder().encode(d) { try? data.write(to: url, options: .atomic) }
    }

    private func commit() {
        save()
        Notifier.reschedule(self)
    }

    func refreshDay() { today = Day.key(Day.logical(Date())); objectWillChange.send() }

    func title(_ k: Kind) -> String {
        let t = settings.titles[k.rawValue] ?? ""
        return t.isEmpty ? k.defaultTitle : t
    }

    // MARK: - Writing

    func add(_ text: String, kind: Kind, due: Date?, hasTime: Bool) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        var p = Pledge(text: t, kind: kind)
        if kind != .routine { p.due = due; p.hasTime = due != nil && hasTime }
        pledges.append(p)
        commit()
    }

    /// Typos can be fixed within ten minutes. After that a promise stands.
    func canAmend(_ p: Pledge) -> Bool { Date().timeIntervalSince(p.created) < 600 }

    func amend(_ p: Pledge, text: String, due: Date?, hasTime: Bool) {
        guard let i = pledges.firstIndex(where: { $0.id == p.id }) else { return }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if canAmend(p), !t.isEmpty { pledges[i].text = t }
        if p.kind != .routine { pledges[i].due = due; pledges[i].hasTime = due != nil && hasTime }
        commit()
    }

    func erase(_ p: Pledge) {
        guard canAmend(p) else { return }
        if let e = p.eventID { settings.erasedEvents = (settings.erasedEvents ?? []) + [e] }
        pledges.removeAll { $0.id == p.id }
        log.removeAll { $0.pledgeID == p.id }
        commit()
    }

    // MARK: - Calendar

    /// New "…약속" events are written in as promises; a moved event moves its deadline.
    /// A deleted event leaves its promise standing: it was written, so it is kept or withdrawn.
    func syncCalendar() {
        guard settings.calendar == true, CalendarSync.authorized else { return }
        let found = CalendarSync.scan(from: Day.logical(Date()))
        var changed = false
        let erased = Set(settings.erasedEvents ?? [])
        for f in found where !erased.contains(f.id) {
            if let i = pledges.firstIndex(where: { $0.eventID == f.id }) {
                guard !pledges[i].closed else { continue }
                let due = f.allDay ? Day.start(f.start) : f.start
                if pledges[i].due != due || pledges[i].hasTime == f.allDay {
                    pledges[i].due = due; pledges[i].hasTime = !f.allDay; changed = true
                }
            } else {
                var p = Pledge(text: f.text, kind: f.kind)
                p.due = f.allDay ? Day.start(f.start) : f.start
                p.hasTime = !f.allDay
                p.eventID = f.id
                pledges.append(p)
                changed = true
            }
        }
        if changed { commit() }
    }

    // MARK: - Keeping

    func isKept(_ p: Pledge) -> Bool {
        p.kind == .routine ? p.keptDays.contains(today) : (p.closed && log.contains { $0.pledgeID == p.id && $0.outcome == .kept })
    }

    func toggle(_ p: Pledge) {
        guard let i = pledges.firstIndex(where: { $0.id == p.id }) else { return }
        if p.kind == .routine {
            if let j = pledges[i].keptDays.firstIndex(of: today) {
                pledges[i].keptDays.remove(at: j)
                log.removeAll { $0.pledgeID == p.id && $0.day == today && $0.outcome == .kept }
            } else {
                pledges[i].keptDays.append(today)
                log.append(LogEntry(pledgeID: p.id, day: today, text: p.text, kind: p.kind, outcome: .kept))
            }
        } else {
            if p.closed {
                guard log.contains(where: { $0.pledgeID == p.id && $0.day == today && $0.outcome == .kept }) else { return }
                pledges[i].closed = false
                log.removeAll { $0.pledgeID == p.id && $0.outcome == .kept }
            } else {
                pledges[i].closed = true
                log.append(LogEntry(pledgeID: p.id, day: today, text: p.text, kind: p.kind, outcome: .kept))
            }
        }
        commit()
    }

    func withdraw(_ item: Pending, reason: String) {
        guard let i = pledges.firstIndex(where: { $0.id == item.pledge.id }) else { return }
        let r = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        let days = item.days.isEmpty ? [item.day] : item.days
        if item.pledge.kind == .routine {
            pledges[i].settledDays.append(contentsOf: days)
        } else {
            pledges[i].closed = true
        }
        for d in days {
            log.append(LogEntry(pledgeID: item.pledge.id, day: d, text: item.pledge.text,
                                kind: item.pledge.kind, outcome: .withdrawn, reason: r))
        }
        commit()
    }

    /// Promise again: a new deadline (or today) for something that slipped.
    func renew(_ item: Pending, due: Date?, hasTime: Bool) {
        guard let i = pledges.firstIndex(where: { $0.id == item.pledge.id }) else { return }
        if item.pledge.kind == .routine {
            pledges[i].settledDays.append(contentsOf: item.days.isEmpty ? [item.day] : item.days)
        } else if item.why == .undated && due == nil {
            pledges[i].lastAsked = today
        } else {
            pledges[i].due = due ?? Day.start(Date())
            pledges[i].hasTime = due != nil && hasTime
        }
        commit()
    }

    func retire(_ p: Pledge, reason: String) {
        guard let i = pledges.firstIndex(where: { $0.id == p.id }) else { return }
        pledges[i].retired = true
        log.append(LogEntry(pledgeID: p.id, day: today, text: p.text, kind: p.kind,
                            outcome: .withdrawn, reason: reason.trimmingCharacters(in: .whitespacesAndNewlines)))
        commit()
    }

    // MARK: - Reading

    func deadline(_ p: Pledge) -> Date? {
        if let d = p.due { return p.hasTime ? d : Day.endOf(d) }
        if p.kind == .once { return Day.endOf(Day.logical(p.created)) }
        return nil
    }

    func items(_ k: Kind) -> [Pledge] {
        let now = Date()
        let start = Day.start(now)
        return pledges.filter { p in
            guard p.kind == k else { return false }
            if k == .routine { return !p.retired }
            if p.closed { return log.contains { $0.pledgeID == p.id && $0.day == today && $0.outcome == .kept } }
            if let d = deadline(p), d <= now { return false }
            return true
        }.sorted { a, b in
            if k == .routine { return a.created < b.created }
            let da = a.due ?? .distantFuture, db = b.due ?? .distantFuture
            return da == db ? a.created < b.created : da < db
        }
    }

    var open: [Pledge] {
        Kind.allCases.flatMap { items($0) }.filter { !isKept($0) }
    }

    var pending: [Pending] {
        let start = Day.logical(Date())
        var out: [Pending] = []
        for p in pledges {
            switch p.kind {
            case .routine:
                guard !p.retired else { continue }
                var d = max(Day.logical(p.created), Day.add(-7, start))
                var missed: [String] = []
                while d < start {
                    let k = Day.key(d)
                    if !p.keptDays.contains(k) && !p.settledDays.contains(k) { missed.append(k) }
                    d = Day.add(1, d)
                }
                if let last = missed.last { out.append(Pending(pledge: p, day: last, why: .missed, days: missed)) }
            case .once, .others:
                guard !p.closed else { continue }
                if let dl = deadline(p) {
                    if dl <= Date() { out.append(Pending(pledge: p, day: Day.key(p.due ?? p.created), why: .missed)) }
                } else if Day.diff(p.created, Date()) >= 3 && p.lastAsked.map({ Day.diff(Day.date($0), Date()) >= 3 }) ?? true {
                    out.append(Pending(pledge: p, day: today, why: .undated))
                }
            }
        }
        return out
    }

    var days: [(String, [LogEntry])] {
        Dictionary(grouping: log, by: \.day)
            .map { ($0.key, $0.value.sorted { $0.at < $1.at }) }
            .sorted { $0.0 > $1.0 }
    }

    // MARK: - Demo

    private func seedDemo() {
        let now = Date()
        let s = Day.start(now)
        let y = Day.key(Day.add(-1, now))
        let y2 = Day.key(Day.add(-2, now))
        var stretch = Pledge(text: "아침 스트레칭 10분", kind: .routine, created: Day.add(-9, now))
        stretch.keptDays = [today, y, y2]
        var book = Pledge(text: "자기 전 책 10쪽", kind: .routine, created: Day.add(-9, now))
        book.keptDays = [y2]
        let call = Pledge(text: "엄마한테 전화하기", kind: .once)
        let meet = Pledge(text: "은아님 저녁 약속", kind: .others,
                          due: Day.cal.date(bySettingHour: 17, minute: 0, second: 0, of: Day.add(10, s)), hasTime: true)
        let doc = Pledge(text: "팀에 기획서 보내기", kind: .others, due: Day.add(3, s))
        let file = Pledge(text: "은아님께 자료 보내드리기", kind: .others)
        pledges = [stretch, book, call, meet, doc, file]
        log = [
            LogEntry(pledgeID: stretch.id, day: today, text: stretch.text, kind: .routine, outcome: .kept),
            LogEntry(pledgeID: stretch.id, day: y, text: stretch.text, kind: .routine, outcome: .kept),
            LogEntry(pledgeID: UUID(), day: y, text: "보고서 초안 마무리", kind: .once, outcome: .kept),
            LogEntry(pledgeID: UUID(), day: y, text: "민수와 점심", kind: .others, outcome: .withdrawn,
                     reason: "민수가 아파서 다음 주로 다시 잡기로 했다"),
            LogEntry(pledgeID: stretch.id, day: y2, text: stretch.text, kind: .routine, outcome: .kept),
            LogEntry(pledgeID: book.id, day: y2, text: book.text, kind: .routine, outcome: .kept),
            LogEntry(pledgeID: UUID(), day: y2, text: "엄마 생신 선물 주문", kind: .once, outcome: .kept),
        ]
        settings.onboarded = true
    }
}

// MARK: - Yesterday's card

struct DayResult: Identifiable {
    var id: String
    var text: String
    var kind: Kind
    var kept: Bool
}

extension Store {
    var yesterday: String { Day.key(Day.add(-1, Day.date(today))) }

    /// Checked = kept (on the day it was checked). Deadline passed that day unchecked = broken. Not yet due = not counted.
    func results(_ day: String) -> [DayResult] {
        var out: [DayResult] = []
        let d = Day.date(day)
        for p in pledges {
            let keptThatDay = log.contains { $0.pledgeID == p.id && $0.day == day && $0.outcome == .kept }
            if keptThatDay { out.append(DayResult(id: p.id.uuidString, text: p.text, kind: p.kind, kept: true)); continue }
            switch p.kind {
            case .routine:
                guard Day.logical(p.created) <= d else { continue }
                if p.retired, let r = log.filter({ $0.pledgeID == p.id && $0.outcome == .withdrawn }).map(\.day).max(), r <= day { continue }
                out.append(DayResult(id: p.id.uuidString, text: p.text, kind: p.kind, kept: false))
            case .once, .others:
                guard let dl = deadline(p), dl <= Date(),
                      Day.key(Day.logical(dl.addingTimeInterval(-1))) == day else { continue }
                let keptInTime = log.contains { $0.pledgeID == p.id && $0.outcome == .kept && $0.day <= day }
                if !keptInTime { out.append(DayResult(id: p.id.uuidString, text: p.text, kind: p.kind, kept: false)) }
            }
        }
        let order = Kind.allCases
        return out.sorted { (order.firstIndex(of: $0.kind)!, $0.kept ? 0 : 1) < (order.firstIndex(of: $1.kind)!, $1.kept ? 0 : 1) }
    }
}
