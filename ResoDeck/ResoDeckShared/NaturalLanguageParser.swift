import Foundation

struct ParsedTrackableItem {
    let title: String
    let category: ItemCategory
    let targetNote: String
    let reminderAt: Date?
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
        var notes: [String] = []
        if let byRange = cleaned.range(of: " by ", options: .caseInsensitive) {
            notes.append(String(cleaned[byRange.lowerBound...]))
            title = String(cleaned[..<byRange.lowerBound])
        }

        if let dateRange = firstMatch(in: title, pattern: datePattern) {
            notes.append(String(title[dateRange]))
            title.replaceSubrange(dateRange, with: "")
        }
        if let timeRange = firstMatch(in: title, pattern: timePattern) {
            notes.append(String(title[timeRange]).trimmingCharacters(in: .whitespaces))
            title.replaceSubrange(timeRange, with: "")
        }
        if let durationRange = title.range(
            of: #"\b\d+\s?(m|min|mins|hr|hrs|h|km|pages|problems)\b"#,
            options: [.regularExpression, .caseInsensitive]
        ) {
            notes.append(String(title[durationRange]))
            title.replaceSubrange(durationRange, with: "")
        }

        let reminderAt = scheduledDate(from: cleaned)
        return ParsedTrackableItem(
            title: ResoDeckText.sanitize(
                title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? cleaned : title,
                maxLength: 120
            ),
            category: category,
            targetNote: ResoDeckText.sanitize(notes.joined(separator: " "), maxLength: 60),
            reminderAt: reminderAt
        )
    }

    private static let datePattern =
        #"(?i)\b(?:\d{4}-\d{1,2}-\d{1,2}|today|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday|jan(?:uary)?\s+\d{1,2}(?:,?\s+\d{4})?|feb(?:ruary)?\s+\d{1,2}(?:,?\s+\d{4})?|mar(?:ch)?\s+\d{1,2}(?:,?\s+\d{4})?|apr(?:il)?\s+\d{1,2}(?:,?\s+\d{4})?|may\s+\d{1,2}(?:,?\s+\d{4})?|jun(?:e)?\s+\d{1,2}(?:,?\s+\d{4})?|jul(?:y)?\s+\d{1,2}(?:,?\s+\d{4})?|aug(?:ust)?\s+\d{1,2}(?:,?\s+\d{4})?|sep(?:tember)?\s+\d{1,2}(?:,?\s+\d{4})?|oct(?:ober)?\s+\d{1,2}(?:,?\s+\d{4})?|nov(?:ember)?\s+\d{1,2}(?:,?\s+\d{4})?|dec(?:ember)?\s+\d{1,2}(?:,?\s+\d{4})?)\b"#
    private static let timePattern =
        #"(?i)\b(?:at\s*)?(?:1[0-2]|0?[1-9])(?::[0-5]\d)?\s*[ap]\.?m\.?\b|\b(?:at\s*)?(?:[01]?\d|2[0-3]):[0-5]\d\b"#

    private static func scheduledDate(from text: String) -> Date? {
        let dateText = firstMatch(in: text, pattern: datePattern).map { String(text[$0]) }
        let timeText = firstMatch(in: text, pattern: timePattern)
            .map { String(text[$0]).replacingOccurrences(of: #"(?i)^at\s*"#, with: "", options: .regularExpression) }
        guard dateText != nil || timeText != nil else { return nil }

        let calendar = Calendar.current
        let now = Date.now
        var day = calendar.startOfDay(for: now)
        if let dateText {
            let lower = dateText.lowercased()
            if lower == "tomorrow" {
                day = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            } else if lower != "today",
                      let weekday = weekdayNumber(lower, calendar: calendar) {
                let current = calendar.component(.weekday, from: day)
                let offset = (weekday - current + 7) % 7
                day = calendar.date(byAdding: .day, value: offset, to: day) ?? day
            } else if let parsedDay = parseMonthDay(dateText, calendar: calendar) {
                day = parsedDay
                if parsedDay < calendar.startOfDay(for: now),
                   firstMatch(in: dateText, pattern: #"\b\d{4}\b"#) == nil,
                   let nextYear = calendar.date(byAdding: .year, value: 1, to: day) {
                    day = nextYear
                }
            }
        }

        var components = calendar.dateComponents([.year, .month, .day], from: day)
        if let timeText, let parsedTime = parseTime(timeText) {
            components.hour = parsedTime.hour
            components.minute = parsedTime.minute
        } else if dateText != nil {
            components.hour = 9
            components.minute = 0
        }
        guard let candidate = calendar.date(from: components) else { return nil }
        if dateText == nil, candidate <= now {
            return calendar.date(byAdding: .day, value: 1, to: candidate)
        }
        return candidate
    }

    private static func parseMonthDay(_ text: String, calendar: Calendar) -> Date? {
        let formats = ["yyyy-MM-dd", "MMM d yyyy", "MMMM d yyyy", "MMM d", "MMMM d"]
        for format in formats {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = format
            let normalized = text
                .replacingOccurrences(of: ",", with: "")
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            if let date = formatter.date(from: normalized) { return date }
        }
        return nil
    }

    private static func parseTime(_ text: String) -> DateComponents? {
        let normalized = text.lowercased()
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: #"(\d)(am|pm)$"#, with: "$1 $2", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        for format in ["h:mm a", "h a", "HH:mm"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            if let date = formatter.date(from: normalized) {
                return Calendar.current.dateComponents([.hour, .minute], from: date)
            }
        }
        return nil
    }

    private static func weekdayNumber(_ value: String, calendar: Calendar) -> Int? {
        let names = calendar.weekdaySymbols.map { $0.lowercased() }
        guard let index = names.firstIndex(where: { $0.hasPrefix(value) }) else { return nil }
        return index + 1
    }

    private static func firstMatch(in text: String, pattern: String) -> Range<String.Index>? {
        guard let expression = try? NSRegularExpression(pattern: pattern),
              let match = expression.firstMatch(
                in: text,
                range: NSRange(text.startIndex..., in: text)
              ),
              let range = Range(match.range, in: text) else {
            return nil
        }
        return range
    }
}
