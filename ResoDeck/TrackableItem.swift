import Foundation

enum ItemCategory: String, CaseIterable, Codable, Identifiable {
    case habit = "Habit"
    case goal = "Goal"
    case item = "Item"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .habit:
            return "flame.fill"
        case .goal:
            return "target"
        case .item:
            return "shippingbox.fill"
        }
    }
}

enum ItemFilter: String, CaseIterable, Identifiable {
    case today = "Today"
    case active = "Active"
    case done = "Done"
    case snoozed = "Snoozed"

    var id: String { rawValue }
}

struct ChallengeBrief: Codable, Equatable {
    var title: String = "BYOA Sprint"
    var constraintNote: String = "Offline-first • 90-min build"
    var updatedAt: Date = .now
}

struct TrackableItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var category: ItemCategory
    var streak: Int = 0
    var isDoneToday: Bool = false
    var targetNote: String = ""
    var snoozedUntil: Date? = nil
    var updatedAt: Date = .now

    var isSnoozed: Bool {
        guard let snoozedUntil else { return false }
        return snoozedUntil > .now
    }

    static let samples: [TrackableItem] = [
        TrackableItem(title: "Morning gym push day", category: .habit, streak: 5, targetNote: "45m"),
        TrackableItem(title: "Daily DSA practice", category: .habit, streak: 12, isDoneToday: true, targetNote: "2 problems"),
        TrackableItem(title: "Ship ResoDeck MVP", category: .goal, streak: 1, targetNote: "by Jan 1"),
        TrackableItem(title: "Pack MacBook charger", category: .item, streak: 0, targetNote: "cafe bag"),
        TrackableItem(title: "Clean up GitHub README", category: .goal, streak: 0, targetNote: "this week")
    ]
}
