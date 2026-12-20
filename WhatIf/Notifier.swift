import Foundation
import UserNotifications

enum Notifier {
    static let morningCategory = "MORNING"
    static let writeAction = "WRITE"

    static func registerCategories() {
        let write = UNTextInputNotificationAction(identifier: writeAction, title: "약속 적기", options: [],
                                                  textInputButtonTitle: "약속하기", textInputPlaceholder: "오늘 지킬 한 가지")
        let morning = UNNotificationCategory(identifier: morningCategory, actions: [write], intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([morning])
    }

    static func requestPermission(_ done: @escaping (Bool) -> Void = { _ in }) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            DispatchQueue.main.async { done(ok) }
        }
    }

    @MainActor
    static func reschedule(_ store: Store) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        var requests: [UNNotificationRequest] = []
        let cal = Day.cal
        let now = Date()

        func at(_ date: Date, id: String, title: String, body: String, category: String? = nil) {
            guard date > now else { return }
            let c = UNMutableNotificationContent()
            c.title = title
            c.body = body
            c.sound = .default
            if let category { c.categoryIdentifier = category }
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            requests.append(UNNotificationRequest(identifier: id, content: c,
                                                  trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
        }
        func clock(_ minutes: Int, on day: Date) -> Date {
            cal.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)!
        }

        let s = store.settings
        let open = store.open
        let routines = store.items(.routine).map(\.text)

        for i in 0..<7 {
            let day = Day.add(i, Day.start(now))
            let routineLine = routines.isEmpty ? "" : "루틴 \(routines.count)개도 기다리고 있어요."
            at(clock(s.morning, on: day), id: "morning-\(i)", title: "오늘은 무엇을 약속하나요?",
               body: routineLine.isEmpty ? "적는 순간, 지키는 약속이 됩니다." : routineLine, category: morningCategory)

            if i == 0 {
                if !open.isEmpty {
                    let byKind = Kind.allCases.compactMap { k -> String? in
                        let n = open.filter { $0.kind == k }.count
                        return n == 0 ? nil : "\(store.title(k)) \(n)"
                    }.joined(separator: " · ")
                    at(clock(s.night, on: day), id: "night-0", title: "아직 지킬 약속이 \(open.count)개 남아 있어요",
                       body: byKind)
                }
            } else {
                at(clock(s.night, on: day), id: "night-\(i)", title: "오늘의 약속, 지켰나요?",
                   body: "남은 약속을 확인해 보세요.")
            }
        }

        for p in store.pledges where p.kind != .routine && !p.closed {
            guard let due = p.due else { continue }
            let id = p.id.uuidString
            let dueDay = Day.start(due)
            // Private: never the promise itself, only its kind and the time left.
            let kind = store.title(p.kind)
            at(clock(9 * 60, on: Day.add(-1, dueDay)), id: id + "-eve", title: "내일까지 지킬 약속이 있어요", body: kind)
            if p.hasTime {
                at(due.addingTimeInterval(-30 * 60), id: id + "-soon", title: "30분 남은 약속이 있어요", body: kind)
            } else {
                at(clock(9 * 60, on: dueDay), id: id + "-day", title: "오늘까지 지킬 약속이 있어요", body: kind)
            }
        }

        for r in requests.prefix(60) { center.add(r) }
    }
}

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if response.actionIdentifier == Notifier.writeAction,
           let text = (response as? UNTextInputNotificationResponse)?.userText {
            Task { @MainActor in
                let store = Store.shared
                store.refreshDay()
                // From the lock screen there is no confirm step for the date, so it is written plainly as today's promise.
                store.add(text, kind: .once, due: nil, hasTime: false)
                completionHandler()
            }
            return
        }
        completionHandler()
    }
}
