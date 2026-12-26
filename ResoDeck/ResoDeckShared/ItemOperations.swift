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
            context.insert(ChallengeBrief())
        }
        try context.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    @MainActor
    static func save(
        _ item: TrackableItemEntity,
        title: String,
        category: ItemCategory,
        targetNote: String,
        reminderAt: Date?,
        in context: ModelContext
    ) async throws {
        let safeTitle = ResoDeckText.sanitize(title, maxLength: 120)
        guard !safeTitle.isEmpty else { throw ItemOperationError.emptyTitle }
        item.title = safeTitle
        item.category = category.rawValue
        item.targetNote = ResoDeckText.sanitize(targetNote, maxLength: 60)
        item.reminderAt = reminderAt
        item.updatedAt = .now
        try context.save()
        try await syncReminder(for: item)
        WidgetCenter.shared.reloadAllTimelines()
    }

    @MainActor
    static func toggleDone(_ item: TrackableItemEntity, in context: ModelContext) async throws {
        item.isDoneToday.toggle()
        if item.isDoneToday {
            item.streak += 1
            item.snoozedUntil = nil
        } else {
            item.streak = max(0, item.streak - 1)
        }
        item.updatedAt = .now
        try context.save()
        try await syncReminder(for: item)
        WidgetCenter.shared.reloadAllTimelines()
    }

    @MainActor
    static func snooze(_ item: TrackableItemEntity, in context: ModelContext) async throws {
        guard !item.isDoneToday else { return }
        let snoozeEnd = Date.now.addingTimeInterval(4 * 60 * 60)
        item.snoozedUntil = snoozeEnd
        if let reminderAt = item.reminderAt, reminderAt < snoozeEnd {
            item.reminderAt = snoozeEnd
        }
        item.updatedAt = .now
        try context.save()
        try await syncReminder(for: item)
        WidgetCenter.shared.reloadAllTimelines()
    }

    @MainActor
    static func delete(_ item: TrackableItemEntity, in context: ModelContext) async throws {
        ReminderManager.shared.cancel(itemID: item.id)
        context.delete(item)
        try context.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    @MainActor
    static func clearExpiredSnoozes(in context: ModelContext) throws {
        let items = try context.fetch(FetchDescriptor<TrackableItemEntity>())
        var changed = false
        for item in items {
            if let snoozedUntil = item.snoozedUntil, snoozedUntil <= .now {
                item.snoozedUntil = nil
                item.updatedAt = .now
                changed = true
            }
        }
        if changed { try context.save() }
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
