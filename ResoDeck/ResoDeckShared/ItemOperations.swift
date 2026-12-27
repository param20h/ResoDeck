import Foundation
import SwiftData
import WidgetKit

enum ItemOperationError: LocalizedError {
    case emptyTitle
    case reminderSyncFailed(String)

    var errorDescription: String? {
        switch self {
        case .emptyTitle:
            "An item needs a title."
        case .reminderSyncFailed(let reason):
            "The item was saved, but its reminder could not be updated: \(reason)"
        }
    }
}

enum ItemOperations {
    @MainActor
    static func seedIfNeeded(in context: ModelContext) throws {
        if try context.fetch(FetchDescriptor<TrackableItemEntity>()).isEmpty {
            TrackableItemEntity.samples().forEach(context.insert)
        }
        if try context.fetch(FetchDescriptor<ChallengeBrief>()).isEmpty {
            context.insert(ChallengeBrief(isSampleData: true))
        }
        try context.save()
        ResoDeckLocalChange.post()
        WidgetCenter.shared.reloadAllTimelines()
    }

    @MainActor
    static func save(
        _ item: TrackableItemEntity,
        title: String,
        category: ItemCategory,
        targetNote: String,
        reminderAt: Date?,
        recurrenceRule: String? = nil,
        in context: ModelContext
    ) async throws {
        let safeTitle = ResoDeckText.sanitize(title, maxLength: 120)
        guard !safeTitle.isEmpty else { throw ItemOperationError.emptyTitle }
        item.title = safeTitle
        item.category = category.rawValue
        item.targetNote = ResoDeckText.sanitize(targetNote, maxLength: 60)
        item.reminderAt = reminderAt
        if let recurrenceRule {
            item.recurrenceRule = recurrenceRule
        }
        item.updatedAt = .now
        item.deletedAt = nil
        item.needsSync = true
        item.isSampleData = false
        try context.save()
        ResoDeckLocalChange.post()
        try await syncReminder(for: item)
        WidgetCenter.shared.reloadAllTimelines()
    }

    @MainActor
    static func toggleDone(_ item: TrackableItemEntity, in context: ModelContext) async throws {
        let wasDoneToday = item.didCompleteToday
        let dayKey = RecurrenceSchedule.dayKey(for: .now)
        item.isDoneToday = !wasDoneToday
        if wasDoneToday {
            item.completedDayKeys.removeAll { $0 == dayKey }
            item.streak = max(0, item.streak - 1)
        } else {
            item.completedDayKeys.append(dayKey)
            item.streak += 1
            item.snoozedUntil = nil
        }
        item.updatedAt = .now
        item.deletedAt = nil
        item.needsSync = true
        item.isSampleData = false
        try context.save()
        ResoDeckLocalChange.post()
        try await syncReminder(for: item)
        WidgetCenter.shared.reloadAllTimelines()
    }

    @MainActor
    static func snooze(_ item: TrackableItemEntity, in context: ModelContext) async throws {
        guard !item.didCompleteToday else { return }
        let snoozeEnd = Date.now.addingTimeInterval(4 * 60 * 60)
        item.snoozedUntil = snoozeEnd
        if let reminderAt = item.reminderAt, reminderAt < snoozeEnd {
            item.reminderAt = snoozeEnd
        }
        item.updatedAt = .now
        item.needsSync = true
        item.isSampleData = false
        try context.save()
        ResoDeckLocalChange.post()
        try await syncReminder(for: item)
        WidgetCenter.shared.reloadAllTimelines()
    }

    @MainActor
    static func completeFocus(
        _ item: TrackableItemEntity,
        minutes: Int,
        in context: ModelContext
    ) async throws {
        guard minutes > 0 else { return }
        item.focusMinutesTotal += minutes
        if !item.didCompleteToday {
            item.completedDayKeys.append(RecurrenceSchedule.dayKey(for: .now))
            item.isDoneToday = true
            item.streak += 1
            item.snoozedUntil = nil
        }
        item.updatedAt = .now
        item.needsSync = true
        item.isSampleData = false
        try context.save()
        ResoDeckLocalChange.post()
        try await syncReminder(for: item)
        WidgetCenter.shared.reloadAllTimelines()
    }

    @MainActor
    static func delete(_ item: TrackableItemEntity, in context: ModelContext) async throws {
        ReminderManager.shared.cancel(itemID: item.id)
        item.deletedAt = .now
        item.updatedAt = .now
        item.needsSync = true
        item.isSampleData = false
        try context.save()
        ResoDeckLocalChange.post()
        WidgetCenter.shared.reloadAllTimelines()
    }

    @MainActor
    static func clearExpiredSnoozes(in context: ModelContext) throws {
        let items = try context.fetch(FetchDescriptor<TrackableItemEntity>())
        var changed = false
        for item in items {
            if item.deletedAt == nil,
               let snoozedUntil = item.snoozedUntil,
               snoozedUntil <= .now {
                item.snoozedUntil = nil
                item.updatedAt = .now
                item.needsSync = true
                changed = true
            }
        }
        if changed {
            try context.save()
            ResoDeckLocalChange.post()
        }
    }

    @MainActor
    private static func syncReminder(for item: TrackableItemEntity) async throws {
        do {
            try await ReminderManager.shared.sync(for: item)
        } catch {
            throw ItemOperationError.reminderSyncFailed(error.localizedDescription)
        }
    }
}
