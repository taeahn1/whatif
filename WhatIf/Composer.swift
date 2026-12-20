import SwiftUI

/// Write one line. Dates in the words are read and offered; nothing is set until confirmed.
struct Composer: View {
    @EnvironmentObject var store: Store
    @Binding var shown: Bool
    var kind: Kind
    var editing: Pledge?

    @State private var text = ""
    @State private var due: Date?
    @State private var hasTime = false
    @State private var suggestion: DateParser.Hit?
    @State private var dismissed: DateParser.Hit?
    @State private var showDue = false
    @FocusState private var focus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                Text(editing == nil ? "새 약속" : "약속 고치기")
                    .font(Typo.sans(13, .medium)).foregroundStyle(Ink.faded)
                Spacer()
                Text(store.title(kind)).font(Typo.serif(13)).foregroundStyle(Ink.faded)
            }

            WritingLine(placeholder: placeholder, text: $text, size: 22, focus: $focus)
                .disabled(editing.map { !store.canAmend($0) } ?? false)

            if let s = suggestion, kind != .routine, due == nil {
                suggestionCard(s).transition(.move(edge: .top).combined(with: .opacity))
            }

            if kind != .routine {
                Button {
                    Haptic.tap(); focus = false
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { showDue.toggle() }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "clock").font(.system(size: 15))
                        Text(due.map { Day.label($0, hasTime: hasTime) + "까지" } ?? "기한 정하기")
                            .font(Typo.sans(15, due == nil ? .regular : .semibold))
                        Spacer()
                        Image(systemName: showDue ? "chevron.up" : "chevron.down").font(.system(size: 12))
                    }
                    .foregroundStyle(due == nil ? Ink.faded : Ink.seal)
                    .padding(.vertical, 4)
                }.buttonStyle(.plain)

                if showDue {
                    DueEditor(due: $due, hasTime: $hasTime).transition(.opacity)
                }
            } else {
                Text("루틴은 매일 다시 나타나요.").font(Typo.sans(13)).foregroundStyle(Ink.faded)
            }

            HoldToSign(title: editing == nil ? "약속하기" : "고친 대로 두기", enabled: !text.trimmingCharacters(in: .whitespaces).isEmpty) {
                if let e = editing {
                    store.amend(e, text: text, due: due, hasTime: hasTime)
                } else {
                    store.add(text, kind: kind, due: due, hasTime: hasTime)
                }
                shown = false
            }

            if let e = editing, store.canAmend(e) {
                Button {
                    Haptic.tap(); store.erase(e); shown = false
                } label: {
                    Text("잘못 적었어요 · 지우기").font(Typo.sans(13)).foregroundStyle(Ink.faded)
                        .frame(maxWidth: .infinity)
                }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 20)
        .onAppear {
            if let e = editing { text = e.text; due = e.due; hasTime = e.hasTime }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { if editing == nil { focus = true } }
        }
        .onChange(of: text) { _, t in
            let hit = DateParser.parse(t)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                suggestion = hit == dismissed ? nil : hit
            }
        }
    }

    private var placeholder: String {
        switch kind {
        case .routine: return "매일 지킬 한 가지"
        case .once: return "나에게 하는 약속"
        case .others: return "누구에게, 무엇을"
        }
    }

    private func suggestionCard(_ s: DateParser.Hit) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "sparkle").font(.system(size: 12)).foregroundStyle(Ink.seal)
                Text("\(Day.label(s.date, hasTime: s.hasTime))까지로 둘까요?")
                    .font(Typo.serif(16, .medium)).foregroundStyle(Ink.ink)
            }
            HStack(spacing: 8) {
                smallButton("확인", strong: true) {
                    due = s.date; hasTime = s.hasTime; suggestion = nil
                }
                smallButton("편집") {
                    due = s.date; hasTime = s.hasTime; suggestion = nil; focus = false; showDue = true
                }
                smallButton("아니요") { dismissed = s; suggestion = nil }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Ink.sealSoft.opacity(0.6)))
    }

    private func smallButton(_ t: String, strong: Bool = false, _ go: @escaping () -> Void) -> some View {
        Button { Haptic.tap(); withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { go() } } label: {
            Text(t).font(Typo.sans(14, strong ? .semibold : .regular))
                .foregroundStyle(strong ? Ink.sheet : Ink.ink)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(Capsule().fill(strong ? Ink.ink : Ink.sheet))
        }.pressable()
    }
}
