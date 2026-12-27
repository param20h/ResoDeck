import Foundation
import SwiftData

@Model
final class TrackableItemEntity {
    var id: UUID = UUID()
    var title: String = ""
    var category: String = ItemCategory.habit.rawValue
    var streak: Int = 0
    var recurrenceRule: String = "daily"
    var isDoneToday: Bool = false
    var focusMinutesTotal: Int = 0
    var completionDates: String = ""
    var targetNote: String = ""
    var snoozedUntil: Date? = nil
    var reminderAt: Date? = nil
    var updatedAt: Date = Date.now
    var deletedAt: Date? = nil
    var syncUserID: String? = nil
    var needsSync: Bool = true
    var isSampleData: Bool = false

    var itemCategory: ItemCategory {
        get { ItemCategory(rawValue: category) ?? .habit }
        set { category = newValue.rawValue }
    }

    var completedDayKeys: [String] {
        get { completionDates.split(separator: ",").map(String.init) }
        set { completionDates = Array(Set(newValue)).sorted().joined(separator: ",") }
    }

    var didCompleteToday: Bool {
        completedDayKeys.contains(RecurrenceSchedule.dayKey(for: .now)) ||
            (isDoneToday && Calendar.current.isDateInToday(updatedAt))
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
        recurrenceRule: String = "daily",
        isDoneToday: Bool = false,
        focusMinutesTotal: Int = 0,
        completionDates: String = "",
        targetNote: String = "",
        snoozedUntil: Date? = nil,
        reminderAt: Date? = nil,
        updatedAt: Date = .now,
        deletedAt: Date? = nil,
        syncUserID: String? = nil,
        needsSync: Bool = true,
        isSampleData: Bool = false
    ) {
        self.id = id
        self.title = ResoDeckText.sanitize(title, maxLength: 120)
        self.category = category.rawValue
        self.streak = streak
        self.recurrenceRule = recurrenceRule
        self.isDoneToday = isDoneToday
        self.focusMinutesTotal = focusMinutesTotal
        self.completionDates = completionDates
        self.targetNote = ResoDeckText.sanitize(targetNote, maxLength: 60)
        self.snoozedUntil = snoozedUntil
        self.reminderAt = reminderAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.syncUserID = syncUserID
        self.needsSync = needsSync
        self.isSampleData = isSampleData
    }

    static func samples() -> [TrackableItemEntity] {
        [
            TrackableItemEntity(title: "Morning gym push day", category: .habit, streak: 5, targetNote: "45m", isSampleData: true),
            TrackableItemEntity(title: "Daily DSA practice", category: .habit, streak: 12, isDoneToday: true, targetNote: "2 problems", isSampleData: true),
            TrackableItemEntity(title: "Ship ResoDeck MVP", category: .goal, streak: 1, targetNote: "by Jan 1", isSampleData: true),
            TrackableItemEntity(title: "Pack MacBook charger", category: .item, targetNote: "cafe bag", isSampleData: true),
            TrackableItemEntity(title: "Clean up GitHub README", category: .goal, targetNote: "this week", isSampleData: true)
        ]
    }
}

@Model
final class ChallengeBrief {
    var id: UUID = UUID()
    var title: String = "BYOA Sprint"
    var constraintNote: String = "Offline-first • 90-min build"
    var updatedAt: Date = Date.now
    var deletedAt: Date? = nil
    var syncUserID: String? = nil
    var needsSync: Bool = true
    var isSampleData: Bool = false

    init(
        id: UUID = UUID(),
        title: String = "BYOA Sprint",
        constraintNote: String = "Offline-first • 90-min build",
        updatedAt: Date = .now,
        deletedAt: Date? = nil,
        syncUserID: String? = nil,
        needsSync: Bool = true,
        isSampleData: Bool = false
    ) {
        self.id = id
        self.title = ResoDeckText.sanitize(title, maxLength: 60)
        self.constraintNote = ResoDeckText.sanitize(constraintNote, maxLength: 100)
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.syncUserID = syncUserID
        self.needsSync = needsSync
        self.isSampleData = isSampleData
    }
}
