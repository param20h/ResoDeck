import Foundation
import SwiftUI

enum ItemCategory: String, CaseIterable, Identifiable, Codable, Hashable {
    case habit
    case goal
    case item

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .habit: "Habit"
        case .goal: "Goal"
        case .item: "Item"
        }
    }

    var symbol: String {
        switch self {
        case .habit: "flame.fill"
        case .goal: "target"
        case .item: "shippingbox.fill"
        }
    }
}

enum ItemFilter: String, CaseIterable, Identifiable {
    case today = "Today"
    case active = "Active"
    case done = "Done"
    case snoozed = "Snoozed"

    var id: String { rawValue }
}

enum RecurrenceSchedule {
    static let daily = "daily"
    static let weekdays = "weekdays"

    static func weekly(on weekday: Int) -> String {
        "weekly:\(min(max(weekday, 1), 7))"
    }

    static func custom(days: Set<Int>) -> String {
        "custom:" + days.filter { (1...7).contains($0) }.sorted()
            .map(String.init).joined(separator: ",")
    }

    static func includes(_ rule: String, on date: Date, calendar: Calendar = .current) -> Bool {
        let weekday = ((calendar.component(.weekday, from: date) + 5) % 7) + 1
        switch rule {
        case daily:
            return true
        case weekdays:
            return weekday <= 5
        default:
            if rule.hasPrefix("weekly:"),
               let scheduledDay = Int(rule.dropFirst("weekly:".count)) {
                return scheduledDay == weekday
            }
            if rule.hasPrefix("custom:") {
                let days = rule.dropFirst("custom:".count)
                    .split(separator: ",")
                    .compactMap { Int($0) }
                return days.contains(weekday)
            }
            return true
        }
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            parts.year ?? 0,
            parts.month ?? 0,
            parts.day ?? 0
        )
    }

    static func label(for rule: String) -> String {
        switch rule {
        case daily: "Daily"
        case weekdays: "Weekdays"
        case let value where value.hasPrefix("weekly:"): "Weekly"
        case let value where value.hasPrefix("custom:"): "Custom days"
        default: "Daily"
        }
    }
}

enum SyncMergePolicy {
    static func decision(
        localNeedsSync: Bool,
        localIsSample: Bool,
        localUpdatedAt: Date,
        localDeletedAt: Date?,
        remoteUpdatedAt: Date,
        remoteDeletedAt: Date?
    ) -> SyncMergeDecision {
        let appliesRemote = shouldApplyRemote(
            localNeedsSync: localNeedsSync,
            localIsSample: localIsSample,
            localUpdatedAt: localUpdatedAt,
            remoteUpdatedAt: remoteUpdatedAt
        )
        return SyncMergeDecision(
            appliesRemote: appliesRemote,
            deletedAt: appliesRemote ? remoteDeletedAt : localDeletedAt
        )
    }

    static func shouldApplyRemote(
        localNeedsSync: Bool,
        localIsSample: Bool,
        localUpdatedAt: Date,
        remoteUpdatedAt: Date
    ) -> Bool {
        !localNeedsSync || localIsSample || localUpdatedAt <= remoteUpdatedAt
    }
}

struct SyncMergeDecision {
    let appliesRemote: Bool
    let deletedAt: Date?
}

enum ExpenseCategory: String, CaseIterable, Identifiable, Hashable {
    case food = "Food"
    case transport = "Transport"
    case fitness = "Fitness"
    case tech = "Tech"
    case other = "Other"

    var id: String { rawValue }
}

enum ExpenseSource: String, CaseIterable {
    case manual
    case backTap = "back_tap"
    case applePay = "apple_pay"
    case sms
}

struct RecurrencePicker: View {
    @Binding var selection: String
    @State private var customDays: Set<Int>

    private let week = Array(1...7)
    private let weeklyRule: String

    init(selection: Binding<String>) {
        _selection = selection
        let currentWeekday = ((Calendar.current.component(.weekday, from: .now) + 5) % 7) + 1
        weeklyRule = RecurrenceSchedule.weekly(on: currentWeekday)
        if selection.wrappedValue.hasPrefix("custom:") {
            let storedDays = selection.wrappedValue.dropFirst("custom:".count)
                .split(separator: ",")
                .compactMap { Int($0) }
            _customDays = State(initialValue: Set(storedDays))
        } else {
            _customDays = State(initialValue: [1, 3, 5])
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Picker("Repeats", selection: $selection) {
                Text("Daily").tag(RecurrenceSchedule.daily)
                Text("Weekdays").tag(RecurrenceSchedule.weekdays)
                Text("Weekly").tag(weeklyRule)
                Text("Custom days").tag("custom")
            }
            .onChange(of: selection) { _, value in
                if value == "custom" {
                    selection = RecurrenceSchedule.custom(days: customDays)
                }
            }
            if selection.hasPrefix("custom:") {
                HStack(spacing: 5) {
                    ForEach(week, id: \.self) { day in
                        let isSelected = customDays.contains(day)
                        Button {
                            if isSelected {
                                customDays.remove(day)
                            } else {
                                customDays.insert(day)
                            }
                            selection = RecurrenceSchedule.custom(days: customDays)
                        } label: {
                            Text(Calendar.current.veryShortStandaloneWeekdaySymbols[day % 7])
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(isSelected ? ResoDeckPalette.charcoal : ResoDeckPalette.secondaryInk)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    isSelected ? ResoDeckPalette.sageWash : ResoDeckPalette.cream,
                                    in: Circle()
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Calendar.current.weekdaySymbols[day % 7])
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
        }
    }
}
