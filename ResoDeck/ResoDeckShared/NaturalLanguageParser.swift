import Foundation

struct ParsedTrackableItem {
    let title: String
    let category: ItemCategory
    let targetNote: String
}

enum NaturalLanguageParser {
    static func parse(_ input: String) -> ParsedTrackableItem {
        let cleaned = ResoDeckText.sanitize(input, maxLength: 180)
        let lower = cleaned.lowercased()

        let category: ItemCategory
        if lower.contains("buy") || lower.contains("pack") || lower.contains("track") ||
            lower.contains("charger") || lower.contains("key") || lower.contains("wallet") {
            category = .item
        } else if lower.contains(" by ") || lower.contains("ship") ||
                    lower.contains("launch") || lower.contains("finish") ||
                    lower.contains("jan") || lower.contains("goal") {
            category = .goal
        } else {
            category = .habit
        }

        var title = cleaned
        var note = ""
        if let byRange = cleaned.range(of: " by ", options: .caseInsensitive) {
            note = String(cleaned[byRange.lowerBound...])
            title = String(cleaned[..<byRange.lowerBound])
        } else if let durationRange = cleaned.range(
            of: #"\b\d+\s?(m|min|mins|hr|hrs|h|km|pages|problems)\b"#,
            options: [.regularExpression, .caseInsensitive]
        ) {
            note = String(cleaned[durationRange])
            title = cleaned.replacingCharacters(in: durationRange, with: "")
        }

        return ParsedTrackableItem(
            title: ResoDeckText.sanitize(title.isEmpty ? cleaned : title, maxLength: 120),
            category: category,
            targetNote: ResoDeckText.sanitize(note, maxLength: 60)
        )
    }
}
