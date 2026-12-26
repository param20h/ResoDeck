import Foundation
import SwiftData

@Model
final class TrackableItemEntity {
    var id: UUID = UUID()
    var title: String = ""
    var category: String = ItemCategory.habit.rawValue
    var streak: Int = 0
    var isDoneToday: Bool = false
    var targetNote: String = ""
    var snoozedUntil: Date? = nil
    var reminderAt: Date? = nil
    var updatedAt: Date = Date.now

    var itemCategory: ItemCategory {
        get { ItemCategory(rawValue: category) ?? .habit }
        set { category = newValue.rawValue }
    }

    var isSnoozed: Bool {
        guard let snoozedUntil else { return false }
        return snoozedUntil > .now
    }

    init(
        id: UUID = UUID(),
        title: String,
        category: ItemCategory = .habit,
        streak: Int = 0,
        isDoneToday: Bool = false,
        targetNote: String = "",
        snoozedUntil: Date? = nil,
        reminderAt: Date? = nil,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.title = ResoDeckText.sanitize(title, maxLength: 120)
        self.category = category.rawValue
        self.streak = streak
        self.isDoneToday = isDoneToday
        self.targetNote = ResoDeckText.sanitize(targetNote, maxLength: 60)
        self.snoozedUntil = snoozedUntil
        self.reminderAt = reminderAt
        self.updatedAt = updatedAt
    }

    static func samples() -> [TrackableItemEntity] {
        [
            TrackableItemEntity(title: "Morning gym push day", category: .habit, streak: 5, targetNote: "45m"),
            TrackableItemEntity(title: "Daily DSA practice", category: .habit, streak: 12, isDoneToday: true, targetNote: "2 problems"),
            TrackableItemEntity(title: "Ship ResoDeck MVP", category: .goal, streak: 1, targetNote: "by Jan 1"),
            TrackableItemEntity(title: "Pack MacBook charger", category: .item, targetNote: "cafe bag"),
            TrackableItemEntity(title: "Clean up GitHub README", category: .goal, targetNote: "this week")
        ]
    }
}

@Model
final class ChallengeBrief {
    var id: UUID = UUID()
    var title: String = "BYOA Sprint"
    var constraintNote: String = "Offline-first • 90-min build"
    var updatedAt: Date = Date.now

    init(
        id: UUID = UUID(),
        title: String = "BYOA Sprint",
        constraintNote: String = "Offline-first • 90-min build",
        updatedAt: Date = .now
    ) {
        self.id = id
        self.title = ResoDeckText.sanitize(title, maxLength: 60)
        self.constraintNote = ResoDeckText.sanitize(constraintNote, maxLength: 100)
        self.updatedAt = updatedAt
    }
}
