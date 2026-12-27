import Foundation
import UserNotifications

enum ReminderError: LocalizedError {
    case permissionDenied

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            "Notifications are disabled for ResoDeck. Enable them in System Settings to schedule reminders."
        }
    }
}

@MainActor
final class ReminderManager {
    static let shared = ReminderManager()

    private let center = UNUserNotificationCenter.current()

    private init() {}

    func sync(for item: TrackableItemEntity) async throws {
        let identifier = notificationIdentifier(for: item.id)
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        guard item.deletedAt == nil,
              !item.didCompleteToday,
              let reminderAt = item.reminderAt,
              reminderAt > .now else { return }
        try await requestAuthorizationIfNeeded()

        let content = UNMutableNotificationContent()
        content.title = item.title
        content.body = item.targetNote.isEmpty ? "A little progress goes a long way." : item.targetNote
        content.sound = .default
        content.userInfo = ["itemID": item.id.uuidString]

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: reminderAt
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try await center.add(request)
    }

    func cancel(itemID: UUID) {
        let identifier = notificationIdentifier(for: itemID)
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }

    func reconcile(items: [TrackableItemEntity]) async throws {
        let validIdentifiers = Set(
            items.compactMap { item -> String? in
                guard item.deletedAt == nil,
                      !item.didCompleteToday,
                      let reminderAt = item.reminderAt,
                      reminderAt > .now else {
                    return nil
                }
                return notificationIdentifier(for: item.id)
            }
        )
        let pendingRequests: [UNNotificationRequest] = await withCheckedContinuation { continuation in
            center.getPendingNotificationRequests { requests in
                continuation.resume(returning: requests)
            }
        }
        let staleIdentifiers = pendingRequests
            .map(\.identifier)
            .filter { $0.hasPrefix("resodeck.reminder.") && !validIdentifiers.contains($0) }
        center.removePendingNotificationRequests(withIdentifiers: staleIdentifiers)

        for item in items {
            try await sync(for: item)
        }
    }

    private func requestAuthorizationIfNeeded() async throws {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return
        case .notDetermined:
            guard try await center.requestAuthorization(options: [.alert, .sound, .badge]) else {
                throw ReminderError.permissionDenied
            }
        case .denied:
            throw ReminderError.permissionDenied
        @unknown default:
            throw ReminderError.permissionDenied
        }
    }

    private func notificationIdentifier(for id: UUID) -> String {
        "resodeck.reminder.\(id.uuidString)"
    }
}
