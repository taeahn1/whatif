import SwiftUI

/// Every promise that was answered, day by day. Nothing here can be erased.
struct RecordView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                Text("기록").font(Typo.serif(40, .semibold)).foregroundStyle(Ink.ink)
                    .padding(.bottom, 30)

                if store.days.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("아직 기록이 없어요.").font(Typo.serif(20)).foregroundStyle(Ink.ink)
                        Text("지킨 약속과 거둔 약속이 날마다 여기에 남아요.")
                            .font(Typo.sans(14)).foregroundStyle(Ink.faded)
                    }
                    .padding(.top, 40)
                }

                ForEach(store.days, id: \.0) { day, entries in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(Day.long(day)).font(Typo.sans(12, .semibold)).foregroundStyle(Ink.faded)
                        ForEach(entries) { e in
                            HStack(alignment: .top, spacing: 14) {
                                mark(e.outcome).padding(.top, 3)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(e.text).font(Typo.serif(17))
                                        .foregroundStyle(e.outcome == .kept ? Ink.ink : Ink.faded)
                                    if let r = e.reason, !r.isEmpty {
                                        Text("“\(r)”").font(Typo.serif(14).italic()).foregroundStyle(Ink.faded)
                                    }
                                }
                                Spacer(minLength: 0)
                                Text(store.title(e.kind) == e.kind.defaultTitle ? e.kind.short : store.title(e.kind))
                                    .font(Typo.sans(11)).foregroundStyle(Ink.ghost)
                            }
                        }
                    }
                    .padding(.vertical, 20)
                    .overlay(alignment: .top) { Rectangle().fill(Ink.rule).frame(height: 1) }
                }
                Color.clear.frame(height: 90)
            }
            .padding(.horizontal, 26).padding(.top, 18)
        }
    }

    @ViewBuilder private func mark(_ o: Outcome) -> some View {
        if o == .kept {
            SealMark(kept: true, size: 16)
        } else {
            Image(systemName: "arrow.uturn.backward").font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Ink.faded).frame(width: 16, height: 16)
        }
    }
}
