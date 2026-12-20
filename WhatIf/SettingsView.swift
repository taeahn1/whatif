import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @FocusState private var focused: Kind?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                Text("설정").font(Typo.serif(40, .semibold)).foregroundStyle(Ink.ink).padding(.bottom, 34)

                label("알림")
                TimeRow(title: "아침, 약속 적기", minutes: Binding(get: { store.settings.morning }, set: { store.settings.morning = $0 }))
                TimeRow(title: "밤, 남은 약속", minutes: Binding(get: { store.settings.night }, set: { store.settings.night = $0 }))
                    .padding(.bottom, 36)

                label("칸 이름")
                ForEach(Kind.allCases) { k in
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("", text: Binding(
                            get: { store.settings.titles[k.rawValue] ?? "" },
                            set: { store.settings.titles[k.rawValue] = $0 }),
                                  prompt: Text(k.defaultTitle).foregroundStyle(Ink.faded))
                            .font(Typo.serif(18)).foregroundStyle(Ink.ink).tint(Ink.seal)
                            .focused($focused, equals: k)
                            .submitLabel(.done)
                        Rectangle().fill(focused == k ? Ink.ink : Ink.rule).frame(height: 1)
                    }
                    .padding(.vertical, 10)
                }
                .padding(.bottom, 40)

                VStack(alignment: .leading, spacing: 10) {
                    Text("What if —").font(Typo.serif(15).italic()).foregroundStyle(Ink.faded)
                    Text("내가 한 약속을,\n내가 전부 지킨다면?").font(Typo.serif(22, .medium)).foregroundStyle(Ink.ink)
                        .lineSpacing(6)
                }
                .padding(.top, 10)
                Color.clear.frame(height: 110)
            }
            .padding(.horizontal, 26).padding(.top, 18)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func label(_ t: String) -> some View {
        Text(t).font(Typo.sans(12, .semibold)).foregroundStyle(Ink.faded).padding(.bottom, 10)
    }
}

struct TimeRow: View {
    var title: String
    @Binding var minutes: Int

    var body: some View {
        HStack {
            Text(title).font(Typo.serif(17)).foregroundStyle(Ink.ink)
            Spacer()
            step("−", -15)
            Text(Day.clock(minutes)).font(Typo.sans(15, .semibold)).monospacedDigit()
                .foregroundStyle(Ink.ink).frame(minWidth: 96)
                .contentTransition(.numericText())
            step("+", 15)
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 1) }
    }

    private func step(_ s: String, _ d: Int) -> some View {
        Button {
            Haptic.tick()
            withAnimation(.snappy) { minutes = (minutes + d + 1440) % 1440 }
        } label: {
            Text(s).font(Typo.sans(18, .light)).foregroundStyle(Ink.ink).frame(width: 34, height: 34)
                .overlay(Circle().strokeBorder(Ink.rule))
        }.pressable()
    }
}
