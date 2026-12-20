import SwiftUI

/// Pick a day and, if wanted, a time. Hand-made calendar, no system picker.
struct DueEditor: View {
    @Binding var due: Date?
    @Binding var hasTime: Bool
    @State private var month: Date = Day.start(Date())
    @State private var minutes: Int = 18 * 60

    private let cal = Day.cal

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            quickRow
            calendar
            timeToggle
            if hasTime && due != nil { timeSection }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard let d = due else { return }
        month = d
        if hasTime {
            let c = cal.dateComponents([.hour, .minute], from: d)
            minutes = (c.hour ?? 18) * 60 + (c.minute ?? 0)
        }
    }

    private var quickRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                quick("기한 없음", nil)
                quick("오늘", 0)
                quick("내일", 1)
                quick("모레", 2)
                quick("이번 주말", weekendOffset)
                quick("다음 주", nextMondayOffset)
            }
        }
    }

    private var timeBinding: Binding<Bool> {
        Binding(get: { hasTime && due != nil }, set: { v in
            if due == nil { due = Day.start(Date()) }
            hasTime = v
            apply()
        })
    }

    private var timeToggle: some View {
        HStack {
            Text("시간").font(Typo.sans(15)).foregroundStyle(Ink.ink)
            Spacer()
            Toggle2(on: timeBinding)
        }
    }

    private static let presets: [Int] = [540, 720, 900, 1080, 1200]

    private func presetTitle(_ m: Int) -> String {
        let h = m / 60
        return "\(h > 12 ? h - 12 : h)시"
    }

    private var timeSection: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                stepper("−", -30)
                Text(Day.clock(minutes))
                    .font(Typo.serif(24, .medium)).monospacedDigit()
                    .frame(maxWidth: .infinity)
                stepper("+", 30)
            }
            HStack(spacing: 8) {
                ForEach(Self.presets, id: \.self) { m in
                    Chip(title: presetTitle(m), on: minutes == m) { minutes = m; apply() }
                }
            }
        }
    }

    private var weekendOffset: Int {
        let w = cal.component(.weekday, from: Date())
        return w == 7 || w == 1 ? 0 : 7 - w
    }
    private var nextMondayOffset: Int {
        let w = cal.component(.weekday, from: Date())
        return (9 - w) % 7 == 0 ? 7 : (9 - w) % 7
    }

    private func quick(_ title: String, _ offset: Int?) -> some View {
        let target = offset.map { Day.add($0, Day.start(Date())) }
        let on: Bool = {
            guard let t = target else { return due == nil }
            guard let d = due else { return false }
            return Day.key(d) == Day.key(t)
        }()
        return Chip(title: title, on: on) {
            if let t = target { due = t; month = t } else { due = nil; hasTime = false }
            apply()
        }
    }

    private func stepper(_ label: String, _ delta: Int) -> some View {
        Button {
            Haptic.tick()
            minutes = (minutes + delta + 24 * 60) % (24 * 60)
            withAnimation(.snappy) { apply() }
        } label: {
            Text(label).font(Typo.sans(22, .light)).foregroundStyle(Ink.ink)
                .frame(width: 48, height: 44)
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Ink.rule))
        }.pressable()
    }

    private func apply() {
        guard let d = due else { return }
        let day = Day.start(d)
        due = hasTime ? cal.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day) : day
    }

    private var calendar: some View {
        let first = cal.date(from: cal.dateComponents([.year, .month], from: month))!
        let count = cal.range(of: .day, in: .month, for: first)!.count
        let lead = (cal.component(.weekday, from: first) + 5) % 7
        let today = Day.start(Date())
        let title = cal.dateComponents([.year, .month], from: first)

        return VStack(spacing: 10) {
            HStack {
                Text("\(title.year!)년 \(title.month!)월").font(Typo.serif(17, .medium)).foregroundStyle(Ink.ink)
                Spacer()
                arrow("chevron.left") { month = cal.date(byAdding: .month, value: -1, to: first)! }
                arrow("chevron.right") { month = cal.date(byAdding: .month, value: 1, to: first)! }
            }
            let cols = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            LazyVGrid(columns: cols, spacing: 6) {
                ForEach(["월", "화", "수", "목", "금", "토", "일"], id: \.self) {
                    Text($0).font(Typo.sans(11)).foregroundStyle(Ink.faded)
                }
                ForEach(0..<(lead + count), id: \.self) { i in
                    if i < lead {
                        Color.clear.frame(height: 36)
                    } else {
                        let d = cal.date(byAdding: .day, value: i - lead, to: first)!
                        let past = d < today
                        let on = due.map { Day.key($0) == Day.key(d) } ?? false
                        Button {
                            guard !past else { return }
                            Haptic.tick(); due = d; apply()
                        } label: {
                            Text("\(i - lead + 1)")
                                .font(Typo.serif(15, on ? .semibold : .regular))
                                .foregroundStyle(on ? Ink.sheet : (past ? Ink.ghost : Ink.ink))
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(on ? Ink.seal : Color.clear))
                                .overlay(Circle().strokeBorder(Day.key(d) == Day.key(today) && !on ? Ink.ink.opacity(0.4) : .clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func arrow(_ name: String, _ go: @escaping () -> Void) -> some View {
        Button { Haptic.tick(); withAnimation(.snappy) { go() } } label: {
            Image(systemName: name).font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.ink)
                .frame(width: 36, height: 32)
        }.pressable()
    }
}

/// A small hand-drawn switch.
struct Toggle2: View {
    @Binding var on: Bool
    var body: some View {
        Button {
            Haptic.tick()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { on.toggle() }
        } label: {
            ZStack(alignment: on ? .trailing : .leading) {
                Capsule().fill(on ? Ink.seal : Ink.rule).frame(width: 48, height: 28)
                Circle().fill(Ink.sheet).frame(width: 22, height: 22).padding(3)
            }
        }.buttonStyle(.plain)
    }
}
