import Foundation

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
