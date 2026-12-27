import AppIntents
import Foundation
import SwiftData
import WidgetKit

struct LogExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Log Expense"
    static var description = IntentDescription("Logs a purchase to ResoDeck and refreshes its widgets.")

    @Parameter(
        title: "Raw Entry or SMS Text",
        requestValueDialog: "What did you spend on?"
    )
    var rawText: String

    @Parameter(title: "Amount (₹)", default: 0)
    var amount: Double

    @Parameter(title: "Merchant", default: "")
    var merchant: String

    @Parameter(title: "Source", default: "back_tap")
    var source: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let normalizedSource = ExpenseSource(rawValue: source.lowercased()) ?? .manual
        let parsedAmount = amount.isFinite && amount > 0
            ? amount
            : ExpenseParser.amount(from: rawText, allowUnmarked: normalizedSource != .sms)

        guard let parsedAmount, parsedAmount.isFinite, parsedAmount > 0 else {
            return .result(dialog: "Couldn't find a valid amount to log.")
        }

        let enteredMerchant = ResoDeckText.sanitize(merchant, maxLength: 60)
        let parsedMerchant = enteredMerchant.isEmpty ? ExpenseParser.merchant(from: rawText) : enteredMerchant
        let safeMerchant = parsedMerchant.isEmpty ? "Expense" : parsedMerchant
        let category = ExpenseParser.category(from: "\(safeMerchant) \(rawText)")
        let categoryValue = category.rawValue
        let sourceValue = normalizedSource.rawValue

        try await MainActor.run {
            let container = try ResoDeckPersistence.makeContainer()
            let context = ModelContext(container)
            let expense = ExpenseEntity(
                amount: parsedAmount,
                merchant: safeMerchant,
                category: ExpenseCategory(rawValue: categoryValue) ?? .other,
                source: ExpenseSource(rawValue: sourceValue) ?? .manual
            )
            context.insert(expense)
            try context.save()
            ResoDeckLocalChange.post()
            WidgetCenter.shared.reloadAllTimelines()
        }

        let formattedAmount = parsedAmount.formatted(
            .currency(code: "INR").locale(Locale(identifier: "en_IN"))
        )
        return .result(dialog: "Logged \(formattedAmount) at \(safeMerchant) under \(category.rawValue).")
    }
}

struct ResoDeckShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogExpenseIntent(),
            phrases: [
                "Log an expense in \(.applicationName)",
                "Add spending to \(.applicationName)"
            ],
            shortTitle: "Log Expense",
            systemImageName: "creditcard"
        )
    }
}
