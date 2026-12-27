import Foundation

enum ResoDeckLocalChange {
    static let notification = Notification.Name("ResoDeckLocalChange")

    static func post() {
        NotificationCenter.default.post(name: notification, object: nil)
    }
}
