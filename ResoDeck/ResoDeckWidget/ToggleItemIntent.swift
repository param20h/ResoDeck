import AppIntents
import SwiftData
import WidgetKit

struct ToggleItemIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle ResoDeck Item"

    @Parameter(title: "Item ID")
    var itemID: String

    init() {}

    init(itemID: String) {
        self.itemID = itemID
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let container = try ResoDeckPersistence.makeContainer()
        let context = ModelContext(container)
        guard let item = try context.fetch(FetchDescriptor<TrackableItemEntity>())
            .first(where: { $0.id.uuidString == itemID && $0.deletedAt == nil }) else {
            throw ToggleItemIntentError.itemNotFound
        }
        try await ItemOperations.toggleDone(item, in: context)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

private enum ToggleItemIntentError: LocalizedError {
    case itemNotFound

    var errorDescription: String? {
        "That ResoDeck item is no longer available."
    }
}
