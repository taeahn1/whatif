import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var store: Store
    @State private var step = 0
    @State private var appear = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            Group {
                switch step {
                case 0:
                    VStack(alignment: .leading, spacing: 22) {
                        Text("What if —").font(Typo.serif(20).italic()).foregroundStyle(Ink.faded)
                        Text("내가 한 약속을,\n내가 전부\n지킨다면?").font(Typo.serif(38, .semibold)).foregroundStyle(Ink.ink)
                            .lineSpacing(8)
                    }
                case 1:
                    VStack(alignment: .leading, spacing: 26) {
                        rule("적은 것만 약속이에요.", "말로 한 약속도, 여기에 적는 순간 지켜야 할 약속이 됩니다.")
                        rule("적었으면 지킵니다.", "지키지 못하면 다시 약속하거나, 이유를 남기고 거둡니다.")
                        rule("기록은 지워지지 않아요.", "지킨 것도, 거둔 것도 그대로 남습니다.")
                    }
                default:
                    VStack(alignment: .leading, spacing: 18) {
                        Text("아침마다\n오늘의 약속을 묻고,\n밤에는 남은 약속을\n알려 드릴게요.")
                            .font(Typo.serif(30, .semibold)).foregroundStyle(Ink.ink).lineSpacing(6)
                        Text("시간은 설정에서 바꿀 수 있어요.").font(Typo.sans(14)).foregroundStyle(Ink.faded)
                    }
                }
            }
            .id(step)
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 14)), removal: .opacity))
            Spacer()

            HStack(spacing: 6) {
                ForEach(0..<3) { i in
                    Capsule().fill(i == step ? Ink.seal : Ink.rule).frame(width: i == step ? 18 : 6, height: 6)
                }
            }
            .padding(.bottom, 26)

            if step < 2 {
                QuietButton(title: "다음", strong: true) {
                    withAnimation(.easeInOut(duration: 0.45)) { step += 1 }
                }
            } else {
                HoldToSign(title: "나는 약속을 지키는 사람", enabled: true) {
                    Notifier.requestPermission { _ in
                        store.settings.onboarded = true
                        Notifier.reschedule(store)
                    }
                }
            }
        }
        .padding(.horizontal, 30).padding(.bottom, 30)
        .opacity(appear ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 1.2)) { appear = true } }
    }

    private func rule(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(Typo.serif(24, .semibold)).foregroundStyle(Ink.ink)
            Text(body).font(Typo.sans(15)).foregroundStyle(Ink.faded).lineSpacing(4)
        }
    }
}
