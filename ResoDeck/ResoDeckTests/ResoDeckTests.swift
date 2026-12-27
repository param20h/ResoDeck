import XCTest
@testable import ResoDeckiOS

final class ResoDeckTests: XCTestCase {
    func testNaturalLanguageParserInfersItemAndDeadline() {
        let parsed = NaturalLanguageParser.parse("Pack MacBook charger by Friday")

        XCTAssertEqual(parsed.title, "Pack MacBook charger")
        XCTAssertEqual(parsed.category, .item)
        XCTAssertEqual(parsed.targetNote, "by Friday")
    }

    func testNaturalLanguageParserReadsTomorrowTimeAndDuration() {
        let parsed = NaturalLanguageParser.parse("Read 20 pages tomorrow at 7pm")
        let reminder = try! XCTUnwrap(parsed.reminderAt)
        let expectedDay = Calendar.current.date(byAdding: .day, value: 1, to: .now)!

        XCTAssertEqual(parsed.title, "Read")
        XCTAssertTrue(parsed.targetNote.contains("20 pages"))
        XCTAssertEqual(Calendar.current.component(.day, from: reminder), Calendar.current.component(.day, from: expectedDay))
        XCTAssertEqual(Calendar.current.component(.hour, from: reminder), 19)
    }

    func testExpenseParserReadsRupeesAndMerchant() {
        let message = "INR 1,299.50 paid at Cafe Brew"

        XCTAssertEqual(ExpenseParser.amount(from: message), 1299.5)
        XCTAssertEqual(ExpenseParser.merchant(from: message), "Cafe Brew")
        XCTAssertEqual(ExpenseParser.category(from: message), .food)
        XCTAssertNil(ExpenseParser.amount(from: "1299.50", allowUnmarked: false))
    }

    func testRecurrenceSchedulesUseISOWeekdays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let monday = calendar.date(from: DateComponents(year: 2024, month: 1, day: 8))!
        let sunday = calendar.date(from: DateComponents(year: 2024, month: 1, day: 7))!

        XCTAssertTrue(RecurrenceSchedule.includes(RecurrenceSchedule.weekdays, on: monday, calendar: calendar))
        XCTAssertFalse(RecurrenceSchedule.includes(RecurrenceSchedule.weekdays, on: sunday, calendar: calendar))
        XCTAssertTrue(RecurrenceSchedule.includes(
            RecurrenceSchedule.weekly(on: 1),
            on: monday,
            calendar: calendar
        ))
        XCTAssertTrue(RecurrenceSchedule.includes(
            RecurrenceSchedule.custom(days: [1, 3]),
            on: monday,
            calendar: calendar
        ))
    }

    func testSyncMergeKeepsNewestTombstoneAndAllowsRestore() {
        let localUpdatedAt = Date(timeIntervalSince1970: 30)
        let localDeletedAt = Date(timeIntervalSince1970: 25)
        let staleRemote = SyncMergePolicy.decision(
            localNeedsSync: true,
            localIsSample: false,
            localUpdatedAt: localUpdatedAt,
            localDeletedAt: localDeletedAt,
            remoteUpdatedAt: Date(timeIntervalSince1970: 20),
            remoteDeletedAt: Date(timeIntervalSince1970: 18)
        )
        XCTAssertFalse(staleRemote.appliesRemote)
        XCTAssertEqual(staleRemote.deletedAt, localDeletedAt)

        let newerRemoteRestore = SyncMergePolicy.decision(
            localNeedsSync: true,
            localIsSample: false,
            localUpdatedAt: localUpdatedAt,
            localDeletedAt: localDeletedAt,
            remoteUpdatedAt: Date(timeIntervalSince1970: 40),
            remoteDeletedAt: nil
        )
        XCTAssertTrue(newerRemoteRestore.appliesRemote)
        XCTAssertNil(newerRemoteRestore.deletedAt)
    }

    func testCSVTransferPreservesQuotedValuesAndTombstone() throws {
        let deletedAt = "2026-01-02T03:04:05Z"
        let record = ResoDeckTransferRecord(
            kind: "expense",
            id: UUID(uuidString: "A1B2C3D4-E5F6-4789-ABCD-EF0123456789"),
            title: nil,
            category: "Food",
            streak: nil,
            recurrenceRule: nil,
            isDoneToday: nil,
            focusMinutesTotal: nil,
            completionDates: nil,
            targetNote: nil,
            snoozedUntil: nil,
            reminderAt: nil,
            amount: 25.5,
            merchant: "Cafe, \"Brew\"",
            source: "manual",
            createdAt: "2026-01-01T03:04:05Z",
            constraintNote: nil,
            updatedAt: deletedAt,
            deletedAt: deletedAt
        )

        let csv = ResoDeckDataTransfer.csvData(from: [record])
        let imported = try ResoDeckDataTransfer.decodeRecords(from: csv, isCSV: true)

        XCTAssertEqual(imported.count, 1)
        XCTAssertEqual(imported[0].merchant, record.merchant)
        XCTAssertEqual(imported[0].deletedAt, deletedAt)
    }
}
