import Foundation

enum ExpenseParser {
    private static let currencyAmountPattern = #"(?:₹|Rs\.?|INR)\s*([0-9][0-9,]*(?:\.\d{1,2})?)"#
    private static let plainAmountPattern = #"\b[0-9][0-9,]*(?:\.\d{1,2})?\b"#

    static func amount(from text: String, allowUnmarked: Bool = true) -> Double? {
        if let amount = firstAmount(in: text, pattern: currencyAmountPattern) {
            return amount
        }
        guard allowUnmarked else { return nil }
        return firstAmount(in: text, pattern: plainAmountPattern)
    }

    static func merchant(from text: String) -> String {
        var cleaned = text.replacingOccurrences(
            of: currencyAmountPattern,
            with: " ",
            options: .regularExpression.union(.caseInsensitive)
        )
        cleaned = cleaned.replacingOccurrences(
            of: #"^\s*[0-9][0-9,]*(?:\.\d{1,2})?\s*"#,
            with: " ",
            options: .regularExpression
        )
        if let merchantStart = cleaned.range(
            of: #"\b(?:at|to|towards|merchant)\s+"#,
            options: .regularExpression.union(.caseInsensitive)
        ) {
            cleaned = String(cleaned[merchantStart.upperBound...])
        }
        cleaned = cleaned.replacingOccurrences(
            of: #"\b(?:has been|was|is)?\s*(?:debited|deducted|spent|paid|payment|purchase|sent|transaction)\s*(?:from|to|at|via|of|for)?\b|\b(?:your|account|a/c|acct|sms|upi|imps|neft)\b|x{2,}\d*"#,
            with: " ",
            options: .regularExpression.union(.caseInsensitive)
        )
        cleaned = cleaned.replacingOccurrences(
            of: #"\s+"#,
            with: " ",
            options: .regularExpression
        )
        return ResoDeckText.sanitize(cleaned, maxLength: 60)
            .trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
    }

    static func category(from text: String) -> ExpenseCategory {
        let lower = text.lowercased()
        if ["coffee", "brew", "swiggy", "zomato", "food", "pizza", "restaurant", "cafe"]
            .contains(where: { lower.contains($0) }) {
            return .food
        }
        if ["uber", "ola", "petrol", "metro", "cab", "bus", "fuel"]
            .contains(where: { lower.contains($0) }) {
            return .transport
        }
        if ["gym", "protein", "whey", "fitness"]
            .contains(where: { lower.contains($0) }) {
            return .fitness
        }
        if ["apple", "cloud", "app", "domain", "software"]
            .contains(where: { lower.contains($0) }) {
            return .tech
        }
        return .other
    }

    private static func firstAmount(in text: String, pattern: String) -> Double? {
        guard let match = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else {
            return nil
        }
        let token = String(text[match])
        let numericToken = token.replacingOccurrences(
            of: #"(?:₹|Rs\.?|INR)\s*"#,
            with: "",
            options: .regularExpression.union(.caseInsensitive)
        ).replacingOccurrences(of: ",", with: "")
        guard let amount = Double(numericToken), amount.isFinite, amount > 0 else { return nil }
        return amount
    }
}
