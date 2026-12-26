import Foundation
import Observation

@Observable
final class ItemStore {
    var items: [TrackableItem] = [] {
        didSet { save() }
    }

    var challenge: ChallengeBrief = ChallengeBrief() {
        didSet { saveChallenge() }
    }

    private let storageKey = "resodeck_items_v1"
    private let challengeKey = "resodeck_challenge_v1"

    init() {
        load()
        loadChallenge()
    }

    // MARK: - Computed Metrics

    var completedTodayCount: Int {
        items.filter(\.isDoneToday).count
    }

    var completionRatio: Double {
        guard !items.isEmpty else { return 0 }
        return Double(completedTodayCount) / Double(items.count)
    }

    var bestStreak: Int {
        items.map(\.streak).max() ?? 0
    }

    func filtered(by filter: ItemFilter, searchText: String) -> [TrackableItem] {
        let base: [TrackableItem]
        switch filter {
        case .today:
            base = items.filter { !$0.isSnoozed }
        case .active:
            base = items.filter { !$0.isDoneToday && !$0.isSnoozed }
        case .done:
            base = items.filter(\.isDoneToday)
        case .snoozed:
            base = items.filter(\.isSnoozed)
        }

        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return base }
        return base.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed) ||
            $0.targetNote.localizedCaseInsensitiveContains(trimmed) ||
            $0.category.rawValue.localizedCaseInsensitiveContains(trimmed)
        }
    }

    // MARK: - Mutations

    func toggleDone(for id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isDoneToday.toggle()
        if items[index].isDoneToday {
            items[index].snoozedUntil = nil
            items[index].streak += 1
        } else {
            items[index].streak = max(0, items[index].streak - 1)
        }
        items[index].updatedAt = .now
    }

    func snooze(id: UUID, hours: TimeInterval = 4) {
        guard let index = items.firstIndex(where: { $0.id == id }),
              !items[index].isDoneToday,
              hours.isFinite,
              hours > 0 else { return }
        items[index].snoozedUntil = .now.addingTimeInterval(hours * 3600)
        items[index].updatedAt = .now
    }

    func updateItem(id: UUID, title: String, category: ItemCategory, targetNote: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let safeTitle = sanitize(title, maxLength: 120)
        guard !safeTitle.isEmpty else { return }
        items[index].title = safeTitle
        items[index].category = category
        items[index].targetNote = sanitize(targetNote, maxLength: 60)
        items[index].updatedAt = .now
    }

    func updateChallenge(title: String, constraintNote: String) {
        let safeTitle = sanitize(title, maxLength: 60)
        guard !safeTitle.isEmpty else { return }
        challenge.title = safeTitle
        challenge.constraintNote = sanitize(constraintNote, maxLength: 100)
        challenge.updatedAt = .now
    }

    func addQuickEntry(_ rawInput: String) {
        let parsed = parseNaturalInput(rawInput)
        guard !parsed.title.isEmpty else { return }
        items.insert(parsed, at: 0)
    }

    func delete(at offsets: IndexSet, in visibleItems: [TrackableItem]) {
        let idsToDelete = offsets.map { visibleItems[$0].id }
        items.removeAll { idsToDelete.contains($0.id) }
    }

    func resetDemoData() {
        items = TrackableItem.samples
    }

    // MARK: - Natural Language Parser

    func parseNaturalInput(_ input: String) -> TrackableItem {
        let cleaned = sanitize(input, maxLength: 180)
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
            note = String(cleaned[byRange.lowerBound...]).trimmingCharacters(in: .whitespaces)
            title = String(cleaned[..<byRange.lowerBound]).trimmingCharacters(in: .whitespaces)
        } else if let durationMatch = cleaned.range(
            of: #"\b\d+\s?(m|min|mins|hr|hrs|h|km|pages|problems)\b"#,
            options: [.regularExpression, .caseInsensitive]
        ) {
            note = String(cleaned[durationMatch]).trimmingCharacters(in: .whitespaces)
            title = cleaned.replacingCharacters(in: durationMatch, with: "").trimmingCharacters(in: .whitespaces)
        }

        let boundedTitle = sanitize(title.isEmpty ? cleaned : title, maxLength: 120)

        return TrackableItem(
            title: boundedTitle,
            category: category,
            streak: 0,
            isDoneToday: false,
            targetNote: sanitize(note, maxLength: 60)
        )
    }

    private func sanitize(_ raw: String, maxLength: Int) -> String {
        let normalized = raw.unicodeScalars.map { scalar -> String in
            if CharacterSet.whitespacesAndNewlines.contains(scalar) {
                return " "
            }
            if CharacterSet.controlCharacters.contains(scalar) {
                return ""
            }
            return String(scalar)
        }.joined()
        let collapsed = normalized
            .components(separatedBy: .whitespaces)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return String(collapsed.prefix(maxLength))
    }

    // MARK: - Persistence

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([TrackableItem].self, from: data),
              !decoded.isEmpty else {
            items = TrackableItem.samples
            return
        }
        items = decoded
    }

    private func saveChallenge() {
        guard let data = try? JSONEncoder().encode(challenge) else { return }
        UserDefaults.standard.set(data, forKey: challengeKey)
    }

    private func loadChallenge() {
        guard let data = UserDefaults.standard.data(forKey: challengeKey),
              let decoded = try? JSONDecoder().decode(ChallengeBrief.self, from: data) else {
            return
        }
        challenge = decoded
    }
}
