import Foundation
import UserNotifications

actor FoodNoteNotificationScheduler {
    static let shared = FoodNoteNotificationScheduler()
    private let center = UNUserNotificationCenter.current()

    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .badge, .sound])
        } catch {
            return false
        }
    }

    func scheduleYearAgoReminders(for restaurants: [Restaurant]) async {
        center.removeAllPendingNotificationRequests()
        let calendar = Calendar.current

        for restaurant in restaurants {
            guard let lastVisit = restaurant.latestVisit,
                  let anniversary = calendar.date(byAdding: .year, value: 1, to: lastVisit.visitedAt) else {
                continue
            }

            var components = calendar.dateComponents([.month, .day], from: anniversary)
            components.hour = 9
            components.minute = 0

            let content = UNMutableNotificationContent()
            content.title = "1年前の今日"
            content.body = "\(restaurant.name) を訪問しました。また行きませんか？"
            content.userInfo = ["restaurantId": restaurant.id.uuidString]

            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let request = UNNotificationRequest(
                identifier: "anniv.\(restaurant.id.uuidString)",
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }
    }
}
