import SwiftUI
import UIKit

/// The 9:16 card itself. Rendered both on screen and into the shared image.
struct ShareCard: View {
    let day: String
    let rows: [DayResult]
    let revealed: Set<String>
    let title: (Kind) -> String
    var onTap: ((DayResult) -> Void)? = nil

    private let cream = Color(red: 0.94, green: 0.91, blue: 0.86)
    private let red = Color(red: 0.75, green: 0.33, blue: 0.25)

    var body: some View {
        let kept = rows.filter(\.kept).count, broken = rows.count - kept
        ZStack {
            Image("ShareBG").resizable().scaledToFill().frame(width: 360, height: 640).clipped()
            VStack(spacing: 0) {
                Text(dateLine).font(.system(size: 12, weight: .medium)).tracking(4).opacity(0.7)
                    .padding(.top, 54)
                HStack(spacing: 46) {
                    number(kept, "지킴", cream)
                    Rectangle().fill(cream.opacity(0.3)).frame(width: 1, height: 96)
                    number(broken, "어김", red)
                }
                .padding(.top, 84)
                VStack(spacing: 0) {
                    ForEach(rows) { r in row(r) }
                }
                .padding(.top, 60)
                Spacer(minLength: 0)
                Text("What if").font(.system(size: 13, design: .serif).italic()).opacity(0.6).padding(.bottom, 30)
            }
            .padding(.horizontal, 34)
            .foregroundStyle(cream)
        }
        .frame(width: 360, height: 640)
    }

    private var dateLine: String {
        let c = Day.cal.dateComponents([.year, .month, .day], from: Day.date(day))
        return "\(c.year!) · \(c.month!) · \(c.day!)"
    }

    private func number(_ n: Int, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 8) {
            Text("\(n)").font(.system(size: 84, weight: .light, design: .serif)).foregroundStyle(color)
            Text(label).font(.system(size: 12, weight: .medium)).tracking(3)
        }
    }

    private func row(_ r: DayResult) -> some View {
        let show = revealed.contains(r.id)
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(r.kept ? "✓" : "✗").font(.system(size: 14, weight: .semibold))
                .foregroundStyle(r.kept ? cream : red).frame(width: 14)
            Text(show ? r.text : "••••••").font(.system(size: 14, design: .serif)).tracking(show ? 0 : 1.5)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(title(r.kind)).font(.system(size: 10.5)).opacity(0.6).lineLimit(1)
        }
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture { onTap?(r) }
    }
}

/// Full-screen: tap a promise to show or hide its words, then save or share.
struct ShareScreen: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var revealed: Set<String> = []
    @State private var saved = false
    @State private var shareItem: ShareItem?

    var body: some View {
        let day = store.yesterday
        let rows = store.results(day)
        ZStack {
            Color(red: 0.07, green: 0.07, blue: 0.06).ignoresSafeArea()
            VStack(spacing: 18) {
                HStack {
                    Button { dismiss() } label: {
                        Text("닫기").font(Typo.sans(15)).foregroundStyle(.white.opacity(0.7))
                    }
                    Spacer()
                    Text("어제의 약속").font(Typo.serif(16)).foregroundStyle(.white.opacity(0.9))
                    Spacer()
                    Text("닫기").font(Typo.sans(15)).opacity(0)
                }
                .padding(.horizontal, 24).padding(.top, 8)

                GeometryReader { g in
                    let s = min(g.size.width / 360, g.size.height / 640)
                    card(day, rows, onTap: { r in
                        Haptic.tick()
                        if revealed.contains(r.id) { revealed.remove(r.id) } else { revealed.insert(r.id) }
                    })
                    .scaleEffect(s)
                    .frame(width: g.size.width, height: g.size.height)
                    .shadow(color: .black.opacity(0.5), radius: 24, y: 10)
                }

                Text(rows.isEmpty ? "어제 센 약속이 없어요" : "약속을 누르면 그 내용만 보여요")
                    .font(Typo.sans(12)).foregroundStyle(.white.opacity(0.5))

                HStack(spacing: 12) {
                    action(saved ? "저장했어요" : "사진 저장") {
                        guard let img = render(day, rows) else { return }
                        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
                        Haptic.seal(); saved = true
                    }
                    action("공유") {
                        guard let img = render(day, rows) else { return }
                        Haptic.tap(); shareItem = ShareItem(image: img)
                    }
                }
                .padding(.horizontal, 24).padding(.bottom, 12)
            }
        }
        .sheet(item: $shareItem) { item in ActivityView(items: [item.image]).ignoresSafeArea() }
    }

    private func card(_ day: String, _ rows: [DayResult], onTap: ((DayResult) -> Void)? = nil) -> ShareCard {
        ShareCard(day: day, rows: rows, revealed: revealed, title: store.title, onTap: onTap)
    }

    @MainActor private func render(_ day: String, _ rows: [DayResult]) -> UIImage? {
        let r = ImageRenderer(content: card(day, rows).environment(\.colorScheme, .dark))
        r.scale = 3
        return r.uiImage
    }

    private func action(_ label: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(label).font(Typo.sans(16, .medium)).foregroundStyle(Color(red: 0.07, green: 0.07, blue: 0.06))
                .frame(maxWidth: .infinity).frame(height: 52)
                .background(Color(red: 0.94, green: 0.91, blue: 0.86), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(Press(scale: 0.97))
    }
}

struct ShareItem: Identifiable { let id = UUID(); let image: UIImage }

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
