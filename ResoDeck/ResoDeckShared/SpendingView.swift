import Charts
import SwiftData
import SwiftUI
import WidgetKit

private struct CategorySpend: Identifiable {
    let category: ExpenseCategory
    let amount: Double

    var id: ExpenseCategory { category }
}

struct SpendingView: View {
    @Environment(\.modelContext) private var modelContext
    #if os(iOS)
    @Environment(\.colorScheme) private var colorScheme
    #endif
    @Query(sort: \ExpenseEntity.createdAt, order: .reverse)
    private var expenses: [ExpenseEntity]

    @State private var showingManualEntry = false
    @State private var alertMessage: String?
    @AppStorage("resodeck.spendingBudgets") private var budgetData = "{}"
    @State private var budgetWarningQueue: [String] = []

    private var activeExpenses: [ExpenseEntity] {
        expenses.filter { $0.deletedAt == nil }
    }

    private var todayTotal: Double {
        let start = Calendar.current.startOfDay(for: .now)
        return activeExpenses
            .filter { $0.createdAt >= start }
            .reduce(0) { $0 + $1.amount }
    }

    private var monthExpenses: [ExpenseEntity] {
        let start = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
        return activeExpenses.filter { $0.createdAt >= start }
    }

    private var categoryTotals: [CategorySpend] {
        ExpenseCategory.allCases.compactMap { category in
            let amount = monthExpenses
                .filter { $0.category == category.rawValue }
                .reduce(0) { $0 + $1.amount }
            return amount > 0 ? CategorySpend(category: category, amount: amount) : nil
        }
    }

    private var monthTotal: Double {
        categoryTotals.reduce(0) { $0 + $1.amount }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("TODAY")
                            .font(.caption.weight(.semibold))
                            .tracking(1.2)
                            .foregroundStyle(ResoDeckPalette.secondaryInk)
                        Text(currency(todayTotal))
                            .font(.system(size: 30, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(ResoDeckPalette.charcoal)
                        Text("\(activeExpenses.filter { $0.createdAt >= Calendar.current.startOfDay(for: .now) }.count) transactions")
                            .font(.caption)
                            .foregroundStyle(ResoDeckPalette.secondaryInk)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(ResoDeckPalette.card, in: RoundedRectangle(cornerRadius: 18))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(ResoDeckPalette.cardBorder, lineWidth: 1)
                    }
                    .listRowInsets(EdgeInsets(top: 3, leading: 0, bottom: 3, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                Section("This month") {
                    if categoryTotals.isEmpty {
                        ContentUnavailableView(
                            "No spending yet",
                            systemImage: "chart.pie",
                            description: Text("Log a purchase to see your category breakdown.")
                        )
                        .listRowBackground(ResoDeckPalette.card)
                    } else {
                        HStack(spacing: 12) {
                            ZStack {
                                Chart(categoryTotals) { entry in
                                    SectorMark(
                                        angle: .value("Amount", entry.amount),
                                        innerRadius: .ratio(0.66),
                                        angularInset: 2
                                    )
                                    .foregroundStyle(categoryColor(entry.category))
                                }
                                .chartLegend(.hidden)
                                .frame(width: 140, height: 140)

                                VStack(spacing: 3) {
                                    Text("MONTH")
                                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                                        .tracking(1)
                                        .foregroundStyle(ResoDeckPalette.secondaryInk)
                                    Text(currency(monthTotal))
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(ResoDeckPalette.charcoal)
                                }
                            }

                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(categoryTotals) { entry in
                                    HStack(spacing: 7) {
                                        Circle()
                                            .fill(categoryColor(entry.category))
                                            .frame(width: 8, height: 8)
                                        Text(entry.category.rawValue)
                                            .font(.caption)
                                            .foregroundStyle(ResoDeckPalette.charcoal)
                                        Spacer(minLength: 4)
                                        Text(currency(entry.amount))
                                            .font(.caption.weight(.medium))
                                            .monospacedDigit()
                                            .foregroundStyle(ResoDeckPalette.secondaryInk)
                                    }
                                }
                            }
                        }
                        .padding(12)
                        .background(ResoDeckPalette.card, in: RoundedRectangle(cornerRadius: 18))
                        .overlay {
                            RoundedRectangle(cornerRadius: 18)
                                .stroke(ResoDeckPalette.cardBorder, lineWidth: 1)
                        }
                        .listRowBackground(Color.clear)
                    }
                }

                Section("Budget caps") {
                    ForEach(ExpenseCategory.allCases) { category in
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Text(category.rawValue)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(ResoDeckPalette.charcoal)
                                Spacer(minLength: 4)
                                budgetInput(for: category, period: .weekly)
                                budgetInput(for: category, period: .monthly)
                            }
                            ForEach(BudgetPeriod.allCases) { period in
                                let budget = budget(for: category, period: period)
                                if budget > 0 {
                                    let spent = spent(for: category, period: period)
                                    ProgressView(value: min(spent / budget, 1))
                                        .tint(spent >= budget ? .red : ResoDeckPalette.sage)
                                    Text("\(period.label): \(currency(spent)) of \(currency(budget))")
                                        .font(.caption)
                                        .foregroundStyle(ResoDeckPalette.secondaryInk)
                                }
                            }
                            if budget(for: category, period: .weekly) == 0 &&
                                budget(for: category, period: .monthly) == 0 {
                                Text("Set a weekly or monthly cap to track this category.")
                                    .font(.caption)
                                    .foregroundStyle(ResoDeckPalette.secondaryInk)
                            }
                        }
                        .padding(.vertical, 3)
                        .listRowBackground(ResoDeckPalette.card)
                    }
                }

                Section("Recent transactions") {
                    if activeExpenses.isEmpty {
                        ContentUnavailableView(
                            "No transactions yet",
                            systemImage: "indianrupeesign.circle",
                            description: Text("Tap + or use a ResoDeck Shortcut to log a purchase.")
                        )
                        .listRowBackground(ResoDeckPalette.card)
                    } else {
                        ForEach(activeExpenses.prefix(50)) { expense in
                            ExpenseRow(expense: expense) { category in
                                do {
                                    try ExpenseOperations.updateCategory(
                                        of: expense,
                                        to: category,
                                        in: modelContext
                                    )
                                    WidgetCenter.shared.reloadAllTimelines()
                                } catch {
                                    alertMessage = error.localizedDescription
                                }
                            }
                            .listRowBackground(ResoDeckPalette.card)
                        }
                        .onDelete(perform: deleteExpenses)
                    }
                }
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            #else
            .listStyle(.inset)
            #endif
            .scrollContentBackground(.hidden)
            .background(ResoDeckPalette.cream)
            #if os(iOS)
            .contentMargins(.bottom, 72, for: .scrollContent)
            #else
            .contentMargins(.bottom, 24, for: .scrollContent)
            #endif
            .navigationTitle("Spending")
            #if os(iOS)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingManualEntry = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(ResoDeckPalette.onAccent)
                            .frame(width: 36, height: 36)
                            .background(ResoDeckPalette.sage, in: Circle())
                    }
                    .accessibilityLabel("Add expense")
                }
            }
            .sheet(isPresented: $showingManualEntry) {
                ManualExpenseSheet()
            }
        }
        .fontDesign(.rounded)
        .onChange(of: monthTotal) { _, _ in checkBudgetWarnings() }
        .task { checkBudgetWarnings() }
        .alert("ResoDeck", isPresented: alertIsPresented) {
            Button("OK", role: .cancel) { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "The transaction could not be updated.")
        }
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: {
                if !$0 {
                    alertMessage = nil
                    presentNextBudgetWarning()
                }
            }
        )
    }

    private var budgets: [String: Double] {
        guard let data = budgetData.data(using: .utf8),
              let values = try? JSONDecoder().decode([String: Double].self, from: data) else {
            return [:]
        }
        return values
    }

    private func budgetInput(for category: ExpenseCategory, period: BudgetPeriod) -> some View {
        HStack(spacing: 3) {
            Text(period.shortLabel)
                .font(.caption2)
                .foregroundStyle(ResoDeckPalette.secondaryInk)
            TextField("—", text: budgetBinding(for: category, period: period))
                .multilineTextAlignment(.trailing)
                .frame(width: 58)
                #if os(iOS)
                .keyboardType(.decimalPad)
                #endif
                .accessibilityLabel("\(category.rawValue) \(period.label.lowercased()) budget")
        }
    }

    private func budgetBinding(
        for category: ExpenseCategory,
        period: BudgetPeriod
    ) -> Binding<String> {
        let key = budgetKey(for: category, period: period)
        return Binding(
            get: {
                guard let value = budgets[key], value > 0 else { return "" }
                return value.formatted(.number.precision(.fractionLength(0...2)))
            },
            set: { input in
                let cleaned = input.filter { $0.isNumber || $0 == "." }
                var values = budgets
                if let value = Double(cleaned), value > 0 {
                    values[key] = value
                } else {
                    values.removeValue(forKey: key)
                }
                do {
                    let data = try JSONEncoder().encode(values)
                    budgetData = String(decoding: data, as: UTF8.self)
                    checkBudgetWarnings()
                } catch {
                    alertMessage = "Couldn't save the budget: \(error.localizedDescription)"
                }
            }
        )
    }

    private func checkBudgetWarnings() {
        let monthStart = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
        var warnings: [String] = []
        for category in ExpenseCategory.allCases {
            for period in BudgetPeriod.allCases {
                let cap = budget(for: category, period: period)
                guard cap > 0 else { continue }
                let currentSpend = spent(for: category, period: period)
                let fraction = currentSpend / cap
                let intervalStart = period == .monthly
                    ? monthStart
                    : Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
                let intervalKey = intervalStart.formatted(.iso8601.year().month().day())
                for threshold in [0.8, 1.0] where fraction >= threshold {
                    let percentage = Int(threshold * 100)
                    let key = "resodeck.budget-alert.\(intervalKey).\(category.rawValue).\(period.rawValue).\(percentage)"
                    guard !UserDefaults.standard.bool(forKey: key) else { continue }
                    UserDefaults.standard.set(true, forKey: key)
                    warnings.append(
                        "\(category.rawValue) spending has reached \(percentage)% of its \(period.label.lowercased()) budget (\(currency(currentSpend)) of \(currency(cap)))."
                    )
                }
            }
        }
        budgetWarningQueue.append(contentsOf: warnings)
        presentNextBudgetWarning()
    }

    private func presentNextBudgetWarning() {
        guard alertMessage == nil, !budgetWarningQueue.isEmpty else { return }
        alertMessage = budgetWarningQueue.removeFirst()
    }

    private func budget(for category: ExpenseCategory, period: BudgetPeriod) -> Double {
        budgets[budgetKey(for: category, period: period)] ?? 0
    }

    private func budgetKey(for category: ExpenseCategory, period: BudgetPeriod) -> String {
        "\(category.rawValue).\(period.rawValue)"
    }

    private func spent(for category: ExpenseCategory, period: BudgetPeriod) -> Double {
        let interval: DateInterval?
        switch period {
        case .weekly:
            interval = Calendar.current.dateInterval(of: .weekOfYear, for: .now)
        case .monthly:
            interval = Calendar.current.dateInterval(of: .month, for: .now)
        }
        guard let interval else { return 0 }
        return activeExpenses.filter {
            $0.category == category.rawValue &&
                $0.createdAt >= interval.start &&
                $0.createdAt < interval.end
        }.reduce(0) { $0 + $1.amount }
    }

    private func deleteExpenses(at offsets: IndexSet) {
        let visible = Array(activeExpenses.prefix(50))
        let selected = offsets.compactMap { index in
            visible.indices.contains(index) ? visible[index] : nil
        }
        do {
            for expense in selected {
                try ExpenseOperations.delete(expense, in: modelContext)
            }
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func currency(_ amount: Double) -> String {
        amount.formatted(.currency(code: "INR").locale(Locale(identifier: "en_IN")))
    }

    private func categoryColor(_ category: ExpenseCategory) -> Color {
        switch category {
        case .food: ResoDeckPalette.blush
        case .transport: ResoDeckPalette.sage
        case .fitness: ResoDeckPalette.sageWash
        case .tech: ResoDeckPalette.lavender
        case .other: ResoDeckPalette.secondaryInk.opacity(0.35)
        }
    }
}

private enum BudgetPeriod: String, CaseIterable, Identifiable, Equatable {
    case weekly
    case monthly

    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var shortLabel: String { self == .weekly ? "Wk" : "Mo" }
}

private struct ExpenseRow: View {
    let expense: ExpenseEntity
    let onCategoryChange: (ExpenseCategory) -> Void

    private var category: ExpenseCategory {
        ExpenseCategory(rawValue: expense.category) ?? .other
    }

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12)
                .fill(categoryTint.opacity(0.55))
                .frame(width: 40, height: 40)
                .overlay {
                    Image(systemName: categorySymbol)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(ResoDeckPalette.charcoal)
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(expense.merchant)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(ResoDeckPalette.charcoal)
                Text("\(expense.createdAt.formatted(date: .abbreviated, time: .shortened)) · \(sourceTitle)")
                    .font(.caption2)
                    .foregroundStyle(ResoDeckPalette.secondaryInk)
            }
            Spacer(minLength: 5)
            VStack(alignment: .trailing, spacing: 4) {
                Text(expense.amount.formatted(.currency(code: "INR").locale(Locale(identifier: "en_IN"))))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(ResoDeckPalette.charcoal)
                Menu {
                    ForEach(ExpenseCategory.allCases) { value in
                        Button(value.rawValue) {
                            onCategoryChange(value)
                        }
                    }
                } label: {
                    Text(category.rawValue)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(ResoDeckPalette.secondaryInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(categoryTint.opacity(0.65), in: Capsule())
                }
                .accessibilityLabel("Change category")
            }
        }
        .padding(.vertical, 4)
    }

    private var categoryTint: Color {
        switch category {
        case .food: ResoDeckPalette.blush
        case .transport: ResoDeckPalette.sage
        case .fitness: ResoDeckPalette.sageWash
        case .tech: ResoDeckPalette.lavender
        case .other: ResoDeckPalette.cream
        }
    }

    private var categorySymbol: String {
        switch category {
        case .food: "cup.and.saucer.fill"
        case .transport: "car.fill"
        case .fitness: "figure.run"
        case .tech: "laptopcomputer"
        case .other: "creditcard"
        }
    }

    private var sourceTitle: String {
        switch ExpenseSource(rawValue: expense.source) ?? .manual {
        case .manual: "Manual"
        case .backTap: "Back Tap"
        case .applePay: "Apple Pay"
        case .sms: "SMS"
        }
    }
}

private struct ManualExpenseSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var amountText = ""
    @State private var merchant = ""
    @State private var category: ExpenseCategory = .other
    @State private var pendingExpense: ExpenseEntity?
    @State private var alertMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Transaction") {
                    TextField("Amount in ₹", text: $amountText)
                    TextField("Merchant", text: $merchant)
                    Picker("Category", selection: $category) {
                        ForEach(ExpenseCategory.allCases) { value in
                            Text(value.rawValue).tag(value)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ResoDeckPalette.cream)
            .navigationTitle("Add expense")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(parsedAmount == nil)
                        .fontWeight(.semibold)
                }
            }

        }
        .fontDesign(.rounded)
        .presentationDetents([.medium])
        .alert("Couldn't save expense", isPresented: alertIsPresented) {
            Button("OK", role: .cancel) { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "The expense could not be saved.")
        }
    }

    private var parsedAmount: Double? {
        ExpenseParser.amount(from: amountText)
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )
    }

    private func save() {
        guard let amount = parsedAmount else { return }
        let safeMerchant = ResoDeckText.sanitize(merchant, maxLength: 60)
        let expense: ExpenseEntity
        if let pendingExpense {
            expense = pendingExpense
        } else {
            expense = ExpenseEntity(
                amount: amount,
                merchant: safeMerchant.isEmpty ? "Expense" : safeMerchant,
                category: category
            )
            modelContext.insert(expense)
            pendingExpense = expense
        }
        do {
            expense.amount = amount
            expense.merchant = safeMerchant.isEmpty ? "Expense" : safeMerchant
            expense.category = category.rawValue
            expense.updatedAt = .now
            expense.deletedAt = nil
            expense.needsSync = true
            try modelContext.save()
            ResoDeckLocalChange.post()
            WidgetCenter.shared.reloadAllTimelines()
            dismiss()
        } catch {
            alertMessage = error.localizedDescription
        }
    }
}

#Preview("Spending · Light") {
    SpendingView()
        .modelContainer(for: ExpenseEntity.self, inMemory: true)
        .preferredColorScheme(.light)
}

#Preview("Spending · Dark") {
    SpendingView()
        .modelContainer(for: ExpenseEntity.self, inMemory: true)
        .preferredColorScheme(.dark)
}
