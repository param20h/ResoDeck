import Foundation
import SwiftData

@Model
final class ExpenseEntity {
    var id: UUID = UUID()
    var amount: Double = 0
    var merchant: String = ""
    var category: String = ExpenseCategory.other.rawValue
    var source: String = ExpenseSource.manual.rawValue
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    var deletedAt: Date? = nil
    var syncUserID: String? = nil
    var needsSync: Bool = true

    init(
        id: UUID = UUID(),
        amount: Double,
        merchant: String,
        category: ExpenseCategory = .other,
        source: ExpenseSource = .manual,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        deletedAt: Date? = nil,
        syncUserID: String? = nil,
        needsSync: Bool = true
    ) {
        self.id = id
        self.amount = amount
        self.merchant = ResoDeckText.sanitize(merchant, maxLength: 60)
        self.category = category.rawValue
        self.source = source.rawValue
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.syncUserID = syncUserID
        self.needsSync = needsSync
    }
}

enum ExpenseOperations {
    @MainActor
    static func updateCategory(
        of expense: ExpenseEntity,
        to category: ExpenseCategory,
        in context: ModelContext
    ) throws {
        expense.category = category.rawValue
        expense.updatedAt = .now
        expense.needsSync = true
        try context.save()
        ResoDeckLocalChange.post()
    }

    @MainActor
    static func delete(_ expense: ExpenseEntity, in context: ModelContext) throws {
        expense.deletedAt = .now
        expense.updatedAt = .now
        expense.needsSync = true
        try context.save()
        ResoDeckLocalChange.post()
    }
}
