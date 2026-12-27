import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import WidgetKit

struct ResoDeckTransferRecord: Codable {
    var kind: String
    var id: UUID?
    var title: String?
    var category: String?
    var streak: Int?
    var recurrenceRule: String?
    var isDoneToday: Bool?
    var focusMinutesTotal: Int?
    var completionDates: String?
    var targetNote: String?
    var snoozedUntil: String?
    var reminderAt: String?
    var amount: Double?
    var merchant: String?
    var source: String?
    var createdAt: String?
    var constraintNote: String?
    var updatedAt: String
    var deletedAt: String?
}

struct ResoDeckExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum ResoDeckDataTransfer {
    private static let columns: [String] = [
        "kind", "id", "title", "category", "streak", "recurrenceRule", "isDoneToday",
        "focusMinutesTotal", "completionDates", "targetNote", "snoozedUntil", "reminderAt",
        "amount", "merchant", "source", "createdAt", "constraintNote", "updatedAt", "deletedAt"
    ]

    @MainActor
    static func exportRecords(in context: ModelContext) throws -> [ResoDeckTransferRecord] {
        let items = try context.fetch(FetchDescriptor<TrackableItemEntity>())
        let expenses = try context.fetch(FetchDescriptor<ExpenseEntity>())
        let challenges = try context.fetch(FetchDescriptor<ChallengeBrief>())
        return items.map { item in
            ResoDeckTransferRecord(
                kind: "item",
                id: item.id,
                title: item.title,
                category: item.category,
                streak: item.streak,
                recurrenceRule: item.recurrenceRule,
                isDoneToday: item.isDoneToday,
                focusMinutesTotal: item.focusMinutesTotal,
                completionDates: item.completionDates,
                targetNote: item.targetNote,
                snoozedUntil: item.snoozedUntil.map(isoString),
                reminderAt: item.reminderAt.map(isoString),
                amount: nil,
                merchant: nil,
                source: nil,
                createdAt: nil,
                constraintNote: nil,
                updatedAt: isoString(item.updatedAt),
                deletedAt: item.deletedAt.map(isoString)
            )
        } + expenses.map { expense in
            ResoDeckTransferRecord(
                kind: "expense",
                id: expense.id,
                title: nil,
                category: expense.category,
                streak: nil,
                recurrenceRule: nil,
                isDoneToday: nil,
                focusMinutesTotal: nil,
                completionDates: nil,
                targetNote: nil,
                snoozedUntil: nil,
                reminderAt: nil,
                amount: expense.amount,
                merchant: expense.merchant,
                source: expense.source,
                createdAt: isoString(expense.createdAt),
                constraintNote: nil,
                updatedAt: isoString(expense.updatedAt),
                deletedAt: expense.deletedAt.map(isoString)
            )
        } + challenges.map { challenge in
            ResoDeckTransferRecord(
                kind: "challenge",
                id: challenge.id,
                title: challenge.title,
                category: nil,
                streak: nil,
                recurrenceRule: nil,
                isDoneToday: nil,
                focusMinutesTotal: nil,
                completionDates: nil,
                targetNote: nil,
                snoozedUntil: nil,
                reminderAt: nil,
                amount: nil,
                merchant: nil,
                source: nil,
                createdAt: nil,
                constraintNote: challenge.constraintNote,
                updatedAt: isoString(challenge.updatedAt),
                deletedAt: challenge.deletedAt.map(isoString)
            )
        }
    }

    static func jsonData(from records: [ResoDeckTransferRecord]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(records)
    }

    static func csvData(from records: [ResoDeckTransferRecord]) -> Data {
        let lines = [joinFields(columns)] + records.map { record in
            let values: [String?] = [
                record.kind, record.id?.uuidString, record.title, record.category,
                record.streak.map { String($0) }, record.recurrenceRule,
                record.isDoneToday.map { String($0) }, record.focusMinutesTotal.map { String($0) },
                record.completionDates, record.targetNote, record.snoozedUntil, record.reminderAt,
                record.amount.map { String($0) }, record.merchant, record.source, record.createdAt,
                record.constraintNote, record.updatedAt, record.deletedAt
            ]
            return joinFields(values.map { csvField($0) })
        }
        return Data(joinFields(lines, separator: "\n").utf8)
    }

    static func decodeRecords(from data: Data, isCSV: Bool) throws -> [ResoDeckTransferRecord] {
        if !isCSV {
            return try JSONDecoder().decode([ResoDeckTransferRecord].self, from: data)
        }
        let rows = try parseCSV(String(decoding: data, as: UTF8.self))
        guard let header = rows.first,
              header == columns,
              rows.dropFirst().allSatisfy({ $0.count == columns.count }) else {
            throw TransferError.invalidCSV
        }
        return rows.dropFirst().map { row in
            let values = Dictionary(uniqueKeysWithValues: zip(columns, row))
            return ResoDeckTransferRecord(
                kind: values["kind"] ?? "",
                id: values["id"].flatMap(UUID.init(uuidString:)),
                title: values["title"],
                category: values["category"],
                streak: values["streak"].flatMap(Int.init),
                recurrenceRule: values["recurrenceRule"],
                isDoneToday: values["isDoneToday"].flatMap(Bool.init),
                focusMinutesTotal: values["focusMinutesTotal"].flatMap(Int.init),
                completionDates: values["completionDates"],
                targetNote: values["targetNote"],
                snoozedUntil: values["snoozedUntil"],
                reminderAt: values["reminderAt"],
                amount: values["amount"].flatMap(Double.init),
                merchant: values["merchant"],
                source: values["source"],
                createdAt: values["createdAt"],
                constraintNote: values["constraintNote"],
                updatedAt: values["updatedAt"] ?? "",
                deletedAt: values["deletedAt"]
            )
        }
    }

    @MainActor
    static func importRecords(
        _ records: [ResoDeckTransferRecord],
        into context: ModelContext
    ) throws {
        for record in records {
            switch record.kind {
            case "item":
                guard record.id != nil,
                      let title = record.title,
                      !ResoDeckText.sanitize(title, maxLength: 120).isEmpty else {
                    throw TransferError.invalidRecord
                }
            case "expense":
                guard record.id != nil, let amount = record.amount, amount.isFinite, amount > 0,
                      let merchant = record.merchant,
                      !ResoDeckText.sanitize(merchant, maxLength: 60).isEmpty else {
                    throw TransferError.invalidRecord
                }
            case "challenge":
                guard let title = record.title,
                      !ResoDeckText.sanitize(title, maxLength: 60).isEmpty else {
                    throw TransferError.invalidRecord
                }
            default:
                throw TransferError.invalidRecord
            }
        }
        let items = try context.fetch(FetchDescriptor<TrackableItemEntity>())
        let expenses = try context.fetch(FetchDescriptor<ExpenseEntity>())
        let challenges = try context.fetch(FetchDescriptor<ChallengeBrief>())
        var itemsByID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        var expensesByID = Dictionary(uniqueKeysWithValues: expenses.map { ($0.id, $0) })
        var challenge = challenges.first

        for record in records {
            let updatedAt = parseDate(record.updatedAt) ?? .now
            let deletedAt = record.deletedAt.flatMap(parseDate)
            switch record.kind {
            case "item":
                guard let id = record.id, let title = record.title else {
                    throw TransferError.invalidRecord
                }
                let item = itemsByID[id] ?? TrackableItemEntity(id: id, title: title)
                item.title = ResoDeckText.sanitize(title, maxLength: 120)
                item.category = record.category ?? ItemCategory.habit.rawValue
                item.streak = max(0, record.streak ?? 0)
                item.recurrenceRule = record.recurrenceRule ?? RecurrenceSchedule.daily
                item.isDoneToday = record.isDoneToday ?? false
                item.focusMinutesTotal = max(0, record.focusMinutesTotal ?? 0)
                item.completionDates = record.completionDates ?? ""
                item.targetNote = ResoDeckText.sanitize(record.targetNote ?? "", maxLength: 60)
                item.snoozedUntil = record.snoozedUntil.flatMap(parseDate)
                item.reminderAt = record.reminderAt.flatMap(parseDate)
                item.updatedAt = updatedAt
                item.deletedAt = deletedAt
                item.needsSync = true
                item.isSampleData = false
                if itemsByID[id] == nil { context.insert(item) }
                itemsByID[id] = item
            case "expense":
                guard let id = record.id, let amount = record.amount,
                      let merchant = record.merchant else {
                    throw TransferError.invalidRecord
                }
                let expense = expensesByID[id] ?? ExpenseEntity(id: id, amount: amount, merchant: merchant)
                expense.amount = amount
                expense.merchant = ResoDeckText.sanitize(merchant, maxLength: 60)
                expense.category = record.category ?? ExpenseCategory.other.rawValue
                expense.source = record.source ?? ExpenseSource.manual.rawValue
                expense.createdAt = record.createdAt.flatMap(parseDate) ?? updatedAt
                expense.updatedAt = updatedAt
                expense.deletedAt = deletedAt
                expense.needsSync = true
                if expensesByID[id] == nil { context.insert(expense) }
                expensesByID[id] = expense
            case "challenge":
                guard let title = record.title else { throw TransferError.invalidRecord }
                let brief = challenge ?? ChallengeBrief()
                brief.title = ResoDeckText.sanitize(title, maxLength: 60)
                brief.constraintNote = ResoDeckText.sanitize(record.constraintNote ?? "", maxLength: 100)
                brief.updatedAt = updatedAt
                brief.deletedAt = deletedAt
                brief.needsSync = true
                brief.isSampleData = false
                if challenge == nil { context.insert(brief) }
                challenge = brief
            default:
                throw TransferError.invalidRecord
            }
        }
        try context.save()
        ResoDeckLocalChange.post()
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static func isoString(_ date: Date) -> String {
        ISO8601DateFormatter().string(from: date)
    }

    private static func parseDate(_ value: String) -> Date? {
        ISO8601DateFormatter().date(from: value)
    }

    private static func csvField(_ value: String?) -> String {
        let value = value ?? ""
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func joinFields(_ values: [String], separator: String = ",") -> String {
        values.enumerated().reduce(into: "") { result, element in
            if element.offset > 0 { result += separator }
            result += element.element
        }
    }

    private static func parseCSV(_ source: String) throws -> [[String]] {
        var rows: [[String]] = [[]]
        var field = ""
        var isQuoted = false
        let characters = Array(source)
        var index = 0

        while index < characters.count {
            let character = characters[index]
            if isQuoted {
                if character == "\"" {
                    if characters.indices.contains(index + 1), characters[index + 1] == "\"" {
                        field.append("\"")
                        index += 1
                    } else {
                        isQuoted = false
                    }
                } else {
                    field.append(character)
                }
            } else {
                switch character {
                case "\"":
                    guard field.isEmpty else { throw TransferError.invalidCSV }
                    isQuoted = true
                case ",":
                    rows[rows.count - 1].append(field)
                    field = ""
                case "\n":
                    rows[rows.count - 1].append(field)
                    rows.append([])
                    field = ""
                case "\r":
                    break
                default:
                    field.append(character)
                }
            }
            index += 1
        }
        guard !isQuoted else { throw TransferError.invalidCSV }
        if !field.isEmpty || !rows[rows.count - 1].isEmpty {
            rows[rows.count - 1].append(field)
        }
        if rows.last?.isEmpty == true { rows.removeLast() }
        return rows
    }

    enum TransferError: LocalizedError {
        case invalidCSV
        case invalidRecord

        var errorDescription: String? {
            switch self {
            case .invalidCSV:
                "The CSV file is not a ResoDeck export or is malformed."
            case .invalidRecord:
                "The import contains an unsupported or incomplete ResoDeck record."
            }
        }
    }
}
