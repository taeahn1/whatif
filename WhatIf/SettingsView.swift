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

                label("캘린더")
                CalendarRow().padding(.bottom, 36)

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

struct CalendarRow: View {
    @EnvironmentObject var store: Store
    @State private var denied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("구글 캘린더 연동").font(Typo.serif(17)).foregroundStyle(Ink.ink)
                Spacer()
                Toggle2(on: Binding(get: { store.settings.calendar == true && CalendarSync.authorized }, set: { on in
                    if !on { store.settings.calendar = false; return }
                    CalendarSync.request { ok in
                        denied = !ok
                        store.settings.calendar = ok
                        if ok { store.syncCalendar() }
                    }
                }))
            }
            Text("이름 끝이 ‘약속’이면 타인과의 약속, ‘내약속’이면 나와의 약속 (이벤트)로 등록돼요. 아이폰 설정 → 캘린더 → 계정에 구글 계정이 있어야 해요.")
                .font(Typo.sans(13)).foregroundStyle(Ink.faded).lineSpacing(3)
            if denied {
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                } label: {
                    Text("캘린더 접근이 꺼져 있어요 · 설정 열기").font(Typo.sans(13, .semibold)).foregroundStyle(Ink.seal)
                }.buttonStyle(.plain)
            }
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.rule).frame(height: 1) }
    }
}
