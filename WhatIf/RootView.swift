import SwiftUI
import EventKit
import UserNotifications

@main
struct WhatIfApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var store = Store.shared

    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    let notifications = NotificationDelegate()
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = notifications
        Notifier.registerCategories()
        return true
    }
}

enum Tab { case today, record, settings }

struct RootView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    @State private var tab: Tab = .today
    @State private var overlay: Overlay = .none

    var body: some View {
        ZStack {
            PaperBackground()
            if !store.settings.onboarded {
                OnboardingView().transition(.opacity)
            } else {
                Group {
                    switch tab {
                    case .today: TodayView(overlay: $overlay)
                    case .record: RecordView()
                    case .settings: SettingsView()
                    }
                }
                .transition(.opacity)
                .safeAreaInset(edge: .bottom) { TabBar(tab: $tab, write: { overlay = .write(.once) }) }

                Sheet(shown: Binding(get: { overlay != .none }, set: { if !$0 { overlay = .none } })) {
                    sheetContent
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: tab)
        .animation(.easeInOut(duration: 0.5), value: store.settings.onboarded)
        .onAppear {
            let a = ProcessInfo.processInfo.arguments
            if a.contains("record") { tab = .record }
            if a.contains("-compose") { overlay = .write(.others) }
        }
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { _ in
            if phase == .active { store.refreshDay(); store.syncCalendar() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            store.syncCalendar(); Notifier.reschedule(store)
        }
        .onChange(of: phase) { _, p in
            if p == .active { CalendarSync.events.refreshSourcesIfNecessary(); store.refreshDay(); store.syncCalendar(); Notifier.reschedule(store) }
        }
    }

    @ViewBuilder private var sheetContent: some View {
        switch overlay {
        case .write(let k): Composer(shown: closer, kind: k, editing: nil).id("w\(k.rawValue)")
        case .edit(let p): Composer(shown: closer, kind: p.kind, editing: p).id("e\(p.id)")
        case .detail(let p): DetailSheet(pledge: p, overlay: $overlay).id("d\(p.id)")
        case .settle(let i): SettleSheet(item: i, overlay: $overlay).id("s\(i.id)")
        case .none: EmptyView()
        }
    }

    private var closer: Binding<Bool> {
        Binding(get: { overlay != .none }, set: { if !$0 { overlay = .none } })
    }
}

struct TabBar: View {
    @Binding var tab: Tab
    var write: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            item("오늘", .today)
            item("기록", .record)
            item("설정", .settings)
            Spacer()
            Button { Haptic.tap(); write() } label: {
                Image(systemName: "pencil.line").font(.system(size: 19, weight: .medium))
                    .foregroundStyle(Ink.sheet)
                    .frame(width: 54, height: 54)
                    .background(Circle().fill(Ink.ink))
            }
            .pressable(scale: 0.92)
            .opacity(tab == .today ? 1 : 0)
            .disabled(tab != .today)
            .accessibilityLabel("약속 적기")
        }
        .padding(.leading, 26).padding(.trailing, 22).padding(.vertical, 10)
        .background(
            LinearGradient(colors: [Ink.paper.opacity(0), Ink.paper.opacity(0.95), Ink.paper], startPoint: .top, endPoint: .center)
                .padding(.top, -30)
                .ignoresSafeArea()
        )
    }

    private func item(_ title: String, _ t: Tab) -> some View {
        Button { Haptic.tick(); tab = t } label: {
            VStack(spacing: 5) {
                Text(title).font(Typo.serif(16, tab == t ? .semibold : .regular))
                    .foregroundStyle(tab == t ? Ink.ink : Ink.faded)
                Circle().fill(tab == t ? Ink.seal : .clear).frame(width: 4, height: 4)
            }
            .padding(.trailing, 22)
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
