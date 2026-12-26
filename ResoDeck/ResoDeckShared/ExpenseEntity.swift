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

    init(
        id: UUID = UUID(),
        amount: Double,
        merchant: String,
        category: ExpenseCategory = .other,
        source: ExpenseSource = .manual,
        createdAt: Date = .now
    ) {
        self.id = id
        self.amount = amount
        self.merchant = ResoDeckText.sanitize(merchant, maxLength: 60)
        self.category = category.rawValue
        self.source = source.rawValue
        self.createdAt = createdAt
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
        try context.save()
    }

    @MainActor
    static func delete(_ expense: ExpenseEntity, in context: ModelContext) throws {
        context.delete(expense)
        try context.save()
    }
}
