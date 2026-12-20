import SwiftUI

/// The circle that becomes a seal when a promise is kept.
struct SealMark: View {
    var kept: Bool
    var size: CGFloat = 24
    @State private var burst = false

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(kept ? Ink.seal : Ink.ghost, lineWidth: kept ? 0 : 1.3)
                .background(Circle().fill(kept ? Ink.seal : Color.clear))
                .scaleEffect(kept ? 1 : 0.94)
            if kept {
                SealCheck()
                    .trim(from: 0, to: kept ? 1 : 0)
                    .stroke(Ink.sheet, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    .frame(width: size * 0.46, height: size * 0.34)
                    .transition(.opacity)
            }
            Circle()
                .stroke(Ink.seal.opacity(burst ? 0 : 0.45), lineWidth: 1)
                .scaleEffect(burst ? 1.9 : 1)
        }
        .frame(width: size, height: size)
        .animation(.spring(response: 0.32, dampingFraction: 0.55), value: kept)
        .onChange(of: kept) { _, now in
            guard now else { return }
            burst = false
            withAnimation(.easeOut(duration: 0.55)) { burst = true }
        }
        .onAppear { burst = true }
    }
}

struct SealCheck: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY + r.height * 0.05))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.36, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        return p
    }
}

/// Press and hold to promise. A promise is signed, not tapped.
struct HoldToSign: View {
    var title: String
    var enabled: Bool
    var action: () -> Void
    @State private var progress: CGFloat = 0
    @State private var holding = false
    @State private var signed = false
    private let duration = 0.6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(enabled ? Ink.ink : Ink.rule)
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Ink.seal)
                    .frame(width: geo.size.width * progress)
                HStack(spacing: 8) {
                    Text(signed ? "약속했습니다" : (holding ? "그대로 누르고 있기" : title))
                        .font(Typo.serif(17, .semibold))
                    if !holding && !signed && enabled {
                        Text("길게").font(Typo.sans(11, .medium)).opacity(0.55)
                    }
                }
                .foregroundStyle(enabled ? Ink.sheet : Ink.faded)
                .frame(maxWidth: .infinity)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .scaleEffect(holding ? 0.98 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: holding)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard enabled, !holding, !signed else { return }
                        holding = true
                        Haptic.tap()
                        withAnimation(.linear(duration: duration)) { progress = 1 }
                        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                            guard holding else { return }
                            signed = true
                            Haptic.seal()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                action()
                                signed = false; holding = false; progress = 0
                            }
                        }
                    }
                    .onEnded { _ in
                        guard !signed else { return }
                        holding = false
                        withAnimation(.easeOut(duration: 0.25)) { progress = 0 }
                    }
            )
        }
        .frame(height: 56)
    }
}

/// A custom bottom sheet over a dimmed page.
struct Sheet<Content: View>: View {
    @Binding var shown: Bool
    @ViewBuilder var content: () -> Content
    @State private var drag: CGFloat = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            if shown {
                Ink.ink.opacity(0.28).ignoresSafeArea()
                    .onTapGesture { close() }
                    .transition(.opacity)
                VStack(spacing: 0) {
                    Capsule().fill(Ink.rule).frame(width: 38, height: 4).padding(.top, 10).padding(.bottom, 6)
                    content()
                }
                .frame(maxWidth: .infinity)
                .background(
                    ZStack { Ink.sheet; Grain() }
                        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous))
                        .ignoresSafeArea(edges: .bottom)
                )
                .offset(y: max(0, drag))
                .gesture(DragGesture()
                    .onChanged { drag = $0.translation.height }
                    .onEnded { v in
                        if v.translation.height > 120 || v.predictedEndTranslation.height > 300 { close() }
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { drag = 0 }
                    })
                .transition(.move(edge: .bottom))
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: shown)
    }

    private func close() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        shown = false
    }
}

struct Chip: View {
    var title: String
    var on: Bool
    var action: () -> Void
    var body: some View {
        Button { Haptic.tick(); action() } label: {
            Text(title)
                .font(Typo.sans(14, on ? .semibold : .regular))
                .foregroundStyle(on ? Ink.sheet : Ink.ink)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(Capsule().fill(on ? Ink.ink : Color.clear))
                .overlay(Capsule().strokeBorder(on ? Color.clear : Ink.rule, lineWidth: 1))
        }
        .pressable()
    }
}

struct QuietButton: View {
    var title: String
    var strong: Bool = false
    var action: () -> Void
    var body: some View {
        Button { Haptic.tap(); action() } label: {
            Text(title)
                .font(Typo.sans(15, strong ? .semibold : .regular))
                .foregroundStyle(strong ? Ink.sheet : Ink.ink)
                .frame(maxWidth: .infinity).padding(.vertical, 13)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(strong ? Ink.ink : Color.clear))
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(strong ? Color.clear : Ink.rule))
        }
        .pressable()
    }
}

/// A plain writing line: no box, just a rule under the words.
struct WritingLine: View {
    var placeholder: String
    @Binding var text: String
    var size: CGFloat = 20
    var focus: FocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder).font(Typo.serif(size)).foregroundStyle(Ink.ghost)
                }
                TextField("", text: $text, axis: .vertical)
                    .font(Typo.serif(size))
                    .foregroundStyle(Ink.ink)
                    .tint(Ink.seal)
                    .focused(focus)
                    .lineLimit(1...4)
            }
            Rectangle().fill(Ink.ink.opacity(0.85)).frame(height: 1)
        }
    }
}
