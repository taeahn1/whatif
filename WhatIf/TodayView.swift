import SwiftUI

enum Overlay: Equatable {
    case none
    case write(Kind)
    case edit(Pledge)
    case detail(Pledge)
    case settle(Pending)
}

struct TodayView: View {
    @EnvironmentObject var store: Store
    @Binding var overlay: Overlay
    @State private var showCard = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                header.padding(.bottom, 28)

                let pending = store.pending
                if !pending.isEmpty {
                    PendingStack(items: pending) { overlay = .settle($0) }
                        .padding(.bottom, 32)
                }

                ForEach(Kind.allCases) { k in
                    section(k).padding(.bottom, 34)
                }
                Color.clear.frame(height: 90)
            }
            .padding(.horizontal, 26)
            .padding(.top, 18)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Day.long(store.today)).font(Typo.sans(13, .medium)).foregroundStyle(Ink.faded)
            HStack(alignment: .lastTextBaseline) {
                Text("약속").font(Typo.serif(40, .semibold)).foregroundStyle(Ink.ink)
                Spacer()
                if !store.results(store.yesterday).isEmpty {
                    Button { Haptic.tap(); showCard = true } label: {
                        Text("어제 카드").font(Typo.sans(13, .medium)).foregroundStyle(Ink.ink)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .overlay(Capsule().strokeBorder(Ink.rule))
                    }
                    .buttonStyle(Press(scale: 0.97))
                }
            }
        }
        .onAppear { if ProcessInfo.processInfo.arguments.contains("-card") { showCard = true } }
        .fullScreenCover(isPresented: $showCard) { ShareScreen().environmentObject(store) }
    }

    private func section(_ k: Kind) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(store.title(k)).font(Typo.serif(15)).foregroundStyle(Ink.faded).padding(.bottom, 8)
            ForEach(store.items(k)) { p in
                PledgeRow(pledge: p, kept: store.isKept(p),
                          onSeal: {
                              Haptic.stamp()
                              withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { store.toggle(p) }
                          },
                          onOpen: { Haptic.tap(); overlay = .detail(p) })
            }
            Button { Haptic.tap(); overlay = .write(k) } label: {
                HStack(spacing: 14) {
                    Circle().strokeBorder(Ink.ghost, style: StrokeStyle(lineWidth: 1.2, dash: [2.5, 3]))
                        .frame(width: 24, height: 24)
                    Text("적기").font(Typo.serif(17)).foregroundStyle(Ink.ghost)
                    Spacer()
                }
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
    }
}

struct PledgeRow: View {
    @EnvironmentObject var store: Store
    var pledge: Pledge
    var kept: Bool
    var onSeal: () -> Void
    var onOpen: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Button(action: onSeal) { SealMark(kept: kept).padding(.top, 1) }
                .buttonStyle(.plain)
                .accessibilityLabel(kept ? "지킨 약속" : "지키면 누르기")
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(pledge.text)
                        .font(Typo.serif(18))
                        .foregroundStyle(kept ? Ink.faded : Ink.ink)
                        .strikethrough(kept, color: Ink.faded)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let d = pledge.due, !kept {
                        DueTag(date: d, hasTime: pledge.hasTime)
                    }
                }
                .contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        .padding(.vertical, 9)
    }
}

struct DueTag: View {
    var date: Date
    var hasTime: Bool
    var body: some View {
        let now = Date()
        let n = Day.diff(now, date)
        let left = date.timeIntervalSince(now)
        let soon = hasTime && left > 0 && left < 24 * 3600
        HStack(spacing: 6) {
            Text(soon ? Day.remaining(left) : (n <= 0 ? "오늘까지" : "D-\(n)"))
                .font(Typo.sans(11, .bold))
                .foregroundStyle(soon || n <= 1 ? Ink.seal : Ink.faded)
            Text(soon ? Day.time(date) : Day.label(date, hasTime: hasTime))
                .font(Typo.sans(12)).foregroundStyle(Ink.faded)
        }
    }
}

/// What slipped stays on top until it is promised again or withdrawn with a reason.
struct PendingStack: View {
    var items: [Pending]
    var open: (Pending) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Rectangle().fill(Ink.seal).frame(width: 14, height: 1.5)
                Text(items.contains { $0.why == .missed } ? "지키지 못한 약속" : "기한을 정할 약속")
                    .font(Typo.sans(12, .semibold)).foregroundStyle(Ink.seal)
            }
            ForEach(items) { item in
                Button { Haptic.tap(); open(item) } label: {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.pledge.text).font(Typo.serif(18)).foregroundStyle(Ink.ink)
                                .multilineTextAlignment(.leading)
                            Text(item.why == .undated ? "언제 지킬지 정해 주세요" : (item.days.count > 1 ? "\(item.days.count)일 지키지 못함" : Day.long(item.day)))
                                .font(Typo.sans(12)).foregroundStyle(Ink.faded)
                        }
                        Spacer()
                        Text("답하기").font(Typo.sans(13, .semibold)).foregroundStyle(Ink.seal)
                    }
                    .padding(18)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Ink.sheet))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Ink.seal.opacity(0.35)))
                }.pressable(scale: 0.98)
            }
        }
    }
}

/// Look at one promise: amend within ten minutes, or withdraw it with a reason.
struct DetailSheet: View {
    @EnvironmentObject var store: Store
    var pledge: Pledge
    @Binding var overlay: Overlay
    @State private var withdrawing = false
    @State private var reason = ""
    @FocusState private var focus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(store.title(pledge.kind)).font(Typo.serif(13)).foregroundStyle(Ink.faded)
            Text(pledge.text).font(Typo.serif(26, .medium)).foregroundStyle(Ink.ink)
            if let d = pledge.due { DueTag(date: d, hasTime: pledge.hasTime) }
            Text("\(Day.long(Day.key(pledge.created)))에 약속함").font(Typo.sans(12)).foregroundStyle(Ink.faded)

            if withdrawing {
                VStack(alignment: .leading, spacing: 12) {
                    Text("거두는 것도 약속을 대하는 방식이에요. 이유를 남겨 주세요.")
                        .font(Typo.sans(14)).foregroundStyle(Ink.ink)
                    WritingLine(placeholder: "왜 거두나요", text: $reason, size: 18, focus: $focus)
                    HoldToSign(title: "거두기", enabled: !reason.trimmingCharacters(in: .whitespaces).isEmpty) {
                        if pledge.kind == .routine {
                            store.retire(pledge, reason: reason)
                        } else {
                            store.withdraw(Pending(pledge: pledge, day: store.today, why: .missed), reason: reason)
                        }
                        overlay = .none
                    }
                }
                .transition(.opacity)
            } else {
                HStack(spacing: 10) {
                    QuietButton(title: store.canAmend(pledge) ? "고치기" : "기한 바꾸기") { overlay = .edit(pledge) }
                        .opacity(pledge.kind == .routine && !store.canAmend(pledge) ? 0.35 : 1)
                        .disabled(pledge.kind == .routine && !store.canAmend(pledge))
                    QuietButton(title: "거두기") {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { withdrawing = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { focus = true }
                    }
                }
            }
        }
        .padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Answer for something that slipped: promise again, or withdraw with a reason.
struct SettleSheet: View {
    @EnvironmentObject var store: Store
    var item: Pending
    @Binding var overlay: Overlay
    @State private var mode = 0
    @State private var due: Date?
    @State private var hasTime = false
    @State private var reason = ""
    @FocusState private var focus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(item.why == .undated ? "기한을 정할 약속" : (item.days.count > 1 ? "\(item.days.count)일 동안 지키지 못한 약속" : "\(Day.long(item.day))의 약속"))
                .font(Typo.sans(13, .medium)).foregroundStyle(Ink.seal)
            Text(item.pledge.text).font(Typo.serif(26, .medium)).foregroundStyle(Ink.ink)

            switch mode {
            case 1:
                DueEditor(due: $due, hasTime: $hasTime)
                HoldToSign(title: "다시 약속하기", enabled: due != nil) {
                    store.renew(item, due: due, hasTime: hasTime); overlay = .none
                }
            case 2:
                Text("거두는 것도 약속을 대하는 방식이에요. 이유를 남겨 주세요.")
                    .font(Typo.sans(14)).foregroundStyle(Ink.ink)
                WritingLine(placeholder: "왜 지키지 못했나요", text: $reason, size: 18, focus: $focus)
                HoldToSign(title: "거두기", enabled: !reason.trimmingCharacters(in: .whitespaces).isEmpty) {
                    store.withdraw(item, reason: reason); overlay = .none
                }
            default:
                VStack(spacing: 10) {
                    if item.pledge.kind == .routine {
                        QuietButton(title: "이유 남기고 넘기기", strong: true) { go(2) }
                    } else {
                        QuietButton(title: item.why == .undated ? "날짜 정하기" : "다시 약속하기", strong: true) {
                            due = Day.start(Date()); go(1)
                        }
                        QuietButton(title: "거두기") { go(2) }
                    }
                }
            }
        }
        .padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func go(_ m: Int) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { mode = m }
        if m == 2 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { focus = true } }
    }
}
