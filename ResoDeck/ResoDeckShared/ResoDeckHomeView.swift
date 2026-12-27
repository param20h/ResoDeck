import Charts
import SwiftData
import SwiftUI

struct ResoDeckHomeView: View {
    @Environment(\.modelContext) private var modelContext
    #if os(iOS)
    @Environment(\.colorScheme) private var colorScheme
    #endif
    @Query(sort: \TrackableItemEntity.updatedAt, order: .reverse)
    private var items: [TrackableItemEntity]
    @Query(sort: \ChallengeBrief.updatedAt, order: .reverse)
    private var challenges: [ChallengeBrief]

    @State private var selectedFilter: ItemFilter = .today
    @State private var searchText = ""
    @State private var activeSheet: DashboardSheet?
    @State private var alertMessage: String?
    @State private var didBootstrap = false

    private var activeItems: [TrackableItemEntity] {
        items.filter { $0.deletedAt == nil }
    }

    private var visibleItems: [TrackableItemEntity] {
        let filtered: [TrackableItemEntity]
        switch selectedFilter {
        case .today:
            filtered = activeItems.filter {
                !$0.isSnoozed && RecurrenceSchedule.includes($0.recurrenceRule, on: .now)
            }
        case .active:
            filtered = activeItems.filter {
                !$0.didCompleteToday &&
                    !$0.isSnoozed &&
                    RecurrenceSchedule.includes($0.recurrenceRule, on: .now)
            }
        case .done:
            filtered = activeItems.filter(\.didCompleteToday)
        case .snoozed:
            filtered = activeItems.filter(\.isSnoozed)
        }

        let query = ResoDeckText.sanitize(searchText, maxLength: 120)
        guard !query.isEmpty else { return filtered }
        return filtered.filter {
            $0.title.localizedCaseInsensitiveContains(query) ||
            $0.targetNote.localizedCaseInsensitiveContains(query) ||
            $0.category.localizedCaseInsensitiveContains(query)
        }
    }

    private var challenge: ChallengeBrief? {
        challenges.first { $0.deletedAt == nil }
    }

    var body: some View {
        TabView {
            dashboard
                .tabItem { Label("Today", systemImage: "checklist") }
            SpendingView()
                .tabItem { Label("Spending", systemImage: "chart.pie") }
            WeeklyInsightsView()
                .tabItem { Label("Insights", systemImage: "chart.bar.xaxis") }
        }
        .background(ResoDeckPalette.cream.ignoresSafeArea())
        .tint(ResoDeckPalette.sage)
        .fontDesign(.rounded)
        .task(bootstrap)
        .onChange(of: reminderRevision) { _, _ in reconcileReminders() }
        .sheet(item: $activeSheet, content: sheetContent)
        .alert(
            "ResoDeck",
            isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "Something went wrong.")
        }
    }

    private var dashboard: some View {
        NavigationStack {
            List {
                challengeSection
                summarySection

                Section {
                    FilterSegmentedControl(selection: $selectedFilter)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0))
                }

                Section {
                    if visibleItems.isEmpty {
                        ContentUnavailableView(
                            "Nothing here",
                            systemImage: "checkmark.circle",
                            description: Text("Tap + to track a habit, goal, or item.")
                        )
                        .listRowBackground(ResoDeckPalette.card)
                    } else {
                        ForEach(visibleItems) { item in
                            TrackableItemRow(
                                item: item,
                                onToggle: { toggle(item) },
                                onEdit: { activeSheet = .edit(item) }
                            )
                            .listRowBackground(ResoDeckPalette.card)
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                if !item.didCompleteToday {
                                    Button {
                                        snooze(item)
                                    } label: {
                                        Label("Snooze 4h", systemImage: "clock.arrow.circlepath")
                                    }
                                    .tint(ResoDeckPalette.lavender)
                                }
                            }
                            .contextMenu {
                                Button("Edit", systemImage: "pencil") {
                                    activeSheet = .edit(item)
                                }
                                if !item.didCompleteToday {
                                    Button("Snooze 4 hours", systemImage: "clock.arrow.circlepath") {
                                        snooze(item)
                                    }
                                }
                            }
                        }
                        .onDelete(perform: deleteItems)
                    }
                } header: {
                    Text("Your rhythm")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ResoDeckPalette.secondaryInk)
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
            .navigationTitle("ResoDeck")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            #endif
            .searchable(
                text: $searchText,
                prompt: Text("Search habits, goals, items")
                    .foregroundColor(ResoDeckPalette.secondaryInk)
            )
            .toolbar {
                ToolbarItem(placement: .secondaryAction) {
                    Button {
                        activeSheet = .settings
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(ResoDeckPalette.secondaryInk)
                    }
                    .accessibilityLabel("Settings")
                }
                #if os(macOS)
                ToolbarItem(placement: .secondaryAction) {
                    Button("Command Palette") {
                        activeSheet = .commandPalette
                    }
                    .keyboardShortcut("k", modifiers: .command)
                }
                #endif
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        activeSheet = .add
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(ResoDeckPalette.onAccent)
                            .frame(width: 36, height: 36)
                            .background(ResoDeckPalette.sage, in: Circle())
                    }
                    .accessibilityLabel("Add a trackable item")
                }
            }
        }
    }

    private var challengeSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Label(challenge?.title ?? "BYOA Sprint", systemImage: "bolt.shield.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ResoDeckPalette.charcoal)
                    Spacer()
                    Text("GDG Jalandhar")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(ResoDeckPalette.secondaryInk)
                }
                Text(challenge?.constraintNote ?? "Offline-first • 90-min build")
                    .font(.caption)
                    .foregroundStyle(ResoDeckPalette.secondaryInk)
                HStack {
                    Spacer()
                    Button("Set Challenge") {
                        activeSheet = .challenge
                    }
                    .font(.caption.weight(.semibold))
                }
            }
            .padding(12)
            .background(ResoDeckPalette.card, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(ResoDeckPalette.cardBorder, lineWidth: 1)
            }
            .listRowInsets(EdgeInsets(top: 3, leading: 0, bottom: 3, trailing: 0))
            .listRowBackground(Color.clear)
        }
    }

    private var summarySection: some View {
        Section {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(ResoDeckPalette.sageWash, lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: completionRatio)
                        .stroke(ResoDeckPalette.sage, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.spring(duration: 0.35), value: completionRatio)
                    Text("\(Int(completionRatio * 100))%")
                        .font(.caption.bold())
                        .monospacedDigit()
                        .foregroundStyle(ResoDeckPalette.charcoal)
                }
                .frame(width: 52, height: 52)

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(completedCount) of \(activeItems.count) done today")
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(ResoDeckPalette.charcoal)
                    Label("Best streak: \(bestStreak) days", systemImage: "flame.fill")
                        .font(.subheadline)
                        .foregroundStyle(ResoDeckPalette.secondaryInk)
                }
                Spacer()
            }
            .padding(12)
            .background(ResoDeckPalette.card, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(ResoDeckPalette.cardBorder, lineWidth: 1)
            }
            .listRowInsets(EdgeInsets(top: 3, leading: 0, bottom: 3, trailing: 0))
            .listRowBackground(Color.clear)
        }
    }

    private var completedCount: Int {
        activeItems.filter(\.didCompleteToday).count
    }

    private var completionRatio: Double {
        guard !activeItems.isEmpty else { return 0 }
        return Double(completedCount) / Double(activeItems.count)
    }

    private var bestStreak: Int {
        activeItems.map(\.streak).max() ?? 0
    }

    private var reminderRevision: String {
        activeItems.map {
            "\($0.id.uuidString):\($0.didCompleteToday):\($0.reminderAt?.timeIntervalSince1970 ?? -1)"
        }.joined(separator: "|")
    }

    @MainActor
    private func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        do {
            try ItemOperations.seedIfNeeded(in: modelContext)
            try ItemOperations.clearExpiredSnoozes(in: modelContext)
            let savedItems = try modelContext.fetch(FetchDescriptor<TrackableItemEntity>())
                .filter { $0.deletedAt == nil }
            try await ReminderManager.shared.reconcile(items: savedItems)
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func toggle(_ item: TrackableItemEntity) {
        Task { @MainActor in
            do {
                try await ItemOperations.toggleDone(item, in: modelContext)
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }

    private func snooze(_ item: TrackableItemEntity) {
        Task { @MainActor in
            do {
                try await ItemOperations.snooze(item, in: modelContext)
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }

    private func deleteItems(at offsets: IndexSet) {
        let selected = offsets.compactMap { index in
            visibleItems.indices.contains(index) ? visibleItems[index] : nil
        }
        Task { @MainActor in
            do {
                for item in selected {
                    try await ItemOperations.delete(item, in: modelContext)
                }
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }

    private func reconcileReminders() {
        let currentItems = activeItems
        Task { @MainActor in
            do {
                try await ReminderManager.shared.reconcile(items: currentItems)
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }

    @ViewBuilder
    private func sheetContent(for sheet: DashboardSheet) -> some View {
        switch sheet {
        case .add:
            QuickAddSheet()
        case .edit(let item):
            ItemEditSheet(item: item)
        case .challenge:
            ChallengeSettingsSheet(challenge: challenge)
        case .settings:
            SettingsView()
        case .commandPalette:
            CommandPaletteView { item in
                searchText = item.title
                activeSheet = .edit(item)
            }
        }
    }
}

private struct FilterSegmentedControl: View {
    @Binding var selection: ItemFilter

    var body: some View {
        HStack(spacing: 4) {
            ForEach(ItemFilter.allCases) { filter in
                let isSelected = selection == filter
                Button {
                    selection = filter
                } label: {
                    Text(filter.rawValue)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(
                            isSelected
                                ? ResoDeckPalette.charcoal
                                : ResoDeckPalette.secondaryInk
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(ResoDeckPalette.sageWash)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(ResoDeckPalette.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(ResoDeckPalette.cardBorder, lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Filter items")
    }
}

private enum DashboardSheet: Identifiable {
    case add
    case edit(TrackableItemEntity)
    case challenge
    case settings
    case commandPalette

    var id: String {
        switch self {
        case .add: "add"
        case .edit(let item): "edit-\(item.id.uuidString)"
        case .challenge: "challenge"
        case .settings: "settings"
        case .commandPalette: "command-palette"
        }
    }
}

#Preview("ResoDeck · Light") {
    ResoDeckHomeView()
        .modelContainer(
            for: [TrackableItemEntity.self, ChallengeBrief.self, ExpenseEntity.self],
            inMemory: true
        )
        .preferredColorScheme(.light)
}

#Preview("ResoDeck · Dark") {
    ResoDeckHomeView()
        .modelContainer(
            for: [TrackableItemEntity.self, ChallengeBrief.self, ExpenseEntity.self],
            inMemory: true
        )
        .preferredColorScheme(.dark)
}

private struct WeeklyInsightsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrackableItemEntity.updatedAt, order: .reverse)
    private var allItems: [TrackableItemEntity]
    @Query(sort: \ExpenseEntity.createdAt, order: .reverse)
    private var allExpenses: [ExpenseEntity]

    @State private var selectedItemID = ""
    @State private var focusMinutes = 25
    @State private var breakMinutes = 5
    @State private var focusPhase: FocusPhase = .focus
    @State private var secondsRemaining = 0
    @State private var timerTask: Task<Void, Never>?
    @State private var alertMessage: String?

    private var items: [TrackableItemEntity] {
        allItems.filter {
            $0.deletedAt == nil && ($0.itemCategory == .habit || $0.itemCategory == .goal)
        }
    }

    private var expenses: [ExpenseEntity] {
        allExpenses.filter { $0.deletedAt == nil }
    }

    private var weekDays: [Date] {
        let today = Calendar.current.startOfDay(for: .now)
        return (0..<7).compactMap {
            Calendar.current.date(byAdding: .day, value: $0 - 6, to: today)
        }
    }

    private var focusItem: TrackableItemEntity? {
        items.first { $0.id.uuidString == selectedItemID } ?? items.first
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Focus session") {
                    VStack(alignment: .leading, spacing: 12) {
                        Picker("Focus on", selection: $selectedItemID) {
                            ForEach(items) { item in
                                Text(item.title).tag(item.id.uuidString)
                            }
                        }
                        .disabled(isRunning)
                        Stepper("Focus: \(focusMinutes) minutes", value: $focusMinutes, in: 5...90, step: 5)
                            .disabled(isRunning)
                        Stepper("Break: \(breakMinutes) minutes", value: $breakMinutes, in: 5...30, step: 5)
                            .disabled(isRunning)
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(timerLabel)
                                .font(.system(size: 38, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(ResoDeckPalette.charcoal)
                            Spacer()
                            Button(isRunning ? "Pause" : "Start \(focusPhase.label.lowercased())") {
                                isRunning ? pauseTimer() : startTimer()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(ResoDeckPalette.sage)
                            .disabled(focusItem == nil)
                        }
                        if let focusItem {
                            Text("\(focusItem.focusMinutesTotal) focus minutes logged · \(focusItem.streak)-day streak")
                                .font(.caption)
                                .foregroundStyle(ResoDeckPalette.secondaryInk)
                        } else {
                            Text("Add a habit or goal to start a focus session.")
                                .font(.caption)
                                .foregroundStyle(ResoDeckPalette.secondaryInk)
                        }
                    }
                    .padding(12)
                    .background(ResoDeckPalette.card, in: RoundedRectangle(cornerRadius: 16))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(ResoDeckPalette.cardBorder, lineWidth: 1)
                    }
                    .listRowBackground(Color.clear)
                }

                Section("Last 7 days") {
                    HStack(spacing: 5) {
                        ForEach(weekDays, id: \.self) { date in
                            let count = completedItems(on: date).count
                            VStack(spacing: 6) {
                                Text(date.formatted(.dateTime.weekday(.narrow)))
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(ResoDeckPalette.secondaryInk)
                                RoundedRectangle(cornerRadius: 7)
                                    .fill(count > 0 ? ResoDeckPalette.sage : ResoDeckPalette.sageWash)
                                    .frame(height: 32)
                                Text("\(count)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(ResoDeckPalette.charcoal)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 8)
                    .listRowBackground(ResoDeckPalette.card)
                    ForEach(items.filter { $0.streak > 0 }.prefix(5)) { item in
                        HStack {
                            Text(item.title)
                                .foregroundStyle(ResoDeckPalette.charcoal)
                            Spacer()
                            Label("\(item.streak)", systemImage: "flame.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ResoDeckPalette.sage)
                                .monospacedDigit()
                        }
                        .listRowBackground(ResoDeckPalette.card)
                    }
                }

                Section("Weekly spend") {
                    Chart(weekDays, id: \.self) { date in
                        BarMark(
                            x: .value("Day", date, unit: .day),
                            y: .value("Spend", spending(on: date))
                        )
                        .foregroundStyle(ResoDeckPalette.sage)
                        .cornerRadius(4)
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading)
                    }
                    .frame(height: 150)
                    .listRowBackground(ResoDeckPalette.card)
                    ForEach(ExpenseCategory.allCases) { category in
                        let amount = weeklyCategorySpend(category)
                        if amount > 0 {
                            HStack {
                                Text(category.rawValue)
                                    .foregroundStyle(ResoDeckPalette.charcoal)
                                Spacer()
                                Text(amount.formatted(.currency(code: "INR").locale(Locale(identifier: "en_IN"))))
                                    .foregroundStyle(ResoDeckPalette.secondaryInk)
                                    .monospacedDigit()
                            }
                            .listRowBackground(ResoDeckPalette.card)
                        }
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
            .contentMargins(.bottom, 72, for: .scrollContent)
            .navigationTitle("Weekly Review")
            .onAppear {
                if selectedItemID.isEmpty { selectedItemID = items.first?.id.uuidString ?? "" }
            }
            .onDisappear { pauseTimer() }
            .alert("Focus session", isPresented: alertIsPresented) {
                Button("OK", role: .cancel) { alertMessage = nil }
            } message: {
                Text(alertMessage ?? "The focus session could not be saved.")
            }
        }
        .fontDesign(.rounded)
    }

    private var isRunning: Bool { timerTask != nil }

    private var timerLabel: String {
        let configuredMinutes = focusPhase == .focus ? focusMinutes : breakMinutes
        let value = secondsRemaining == 0 ? configuredMinutes * 60 : secondsRemaining
        return String(format: "%02d:%02d", value / 60, value % 60)
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )
    }

    private func completedItems(on date: Date) -> [TrackableItemEntity] {
        let key = RecurrenceSchedule.dayKey(for: date)
        return items.filter { item in
            item.completedDayKeys.contains(key) ||
                (item.isDoneToday && Calendar.current.isDate(item.updatedAt, inSameDayAs: date))
        }
    }

    private func spending(on date: Date) -> Double {
        expenses.filter { Calendar.current.isDate($0.createdAt, inSameDayAs: date) }
            .reduce(0) { $0 + $1.amount }
    }

    private func weeklyCategorySpend(_ category: ExpenseCategory) -> Double {
        guard let start = weekDays.first,
              let end = Calendar.current.date(byAdding: .day, value: 1, to: weekDays.last ?? .now) else {
            return 0
        }
        return expenses.filter {
            $0.category == category.rawValue && $0.createdAt >= start && $0.createdAt < end
        }.reduce(0) { $0 + $1.amount }
    }

    private func startTimer() {
        guard let focusItem else { return }
        if secondsRemaining == 0 { secondsRemaining = focusMinutes * 60 }
        timerTask = Task { @MainActor in
            while secondsRemaining > 0 {
                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return
                }
                secondsRemaining -= 1
            }
            timerTask = nil
            do {
                if focusPhase == .focus {
                    try await ItemOperations.completeFocus(focusItem, minutes: focusMinutes, in: modelContext)
                    focusPhase = .break
                    secondsRemaining = breakMinutes * 60
                } else {
                    focusPhase = .focus
                    secondsRemaining = focusMinutes * 60
                }
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }

    private func pauseTimer() {
        timerTask?.cancel()
        timerTask = nil
    }
}

private enum FocusPhase {
    case focus
    case `break`

    var label: String {
        switch self {
        case .focus: "Focus"
        case .break: "Break"
        }
    }
}

private struct TrackableItemRow: View {
    let item: TrackableItemEntity
    let onToggle: () -> Void
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 11) {
            Button(action: onToggle) {
                Image(systemName: item.didCompleteToday ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.didCompleteToday ? ResoDeckPalette.sage : ResoDeckPalette.secondaryInk.opacity(0.6))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.didCompleteToday ? "Mark incomplete" : "Mark complete")
            #if os(iOS)
                .sensoryFeedback(.success, trigger: item.didCompleteToday)
            #endif

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.body.weight(.medium))
                    .strikethrough(item.didCompleteToday, color: ResoDeckPalette.secondaryInk)
                    .foregroundStyle(item.didCompleteToday ? ResoDeckPalette.secondaryInk : ResoDeckPalette.charcoal)
                HStack(spacing: 8) {
                    Label(item.itemCategory.displayName, systemImage: item.itemCategory.symbol)
                    if !item.targetNote.isEmpty {
                        Text("• \(item.targetNote)")
                    }
                }
                .font(.caption)
                .foregroundStyle(ResoDeckPalette.secondaryInk)
                if let reminderAt = item.reminderAt, reminderAt > .now, !item.didCompleteToday {
                    Label(reminderAt.formatted(date: .omitted, time: .shortened), systemImage: "bell.badge.fill")
                        .font(.caption2)
                        .foregroundStyle(ResoDeckPalette.secondaryInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ResoDeckPalette.lavender.opacity(0.7), in: Capsule())
                }
            }
            Spacer(minLength: 4)
            if item.streak > 0 {
                Text("\(item.streak)d")
                    .font(.caption.bold())
                    .monospacedDigit()
                    .foregroundStyle(ResoDeckPalette.sage)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(ResoDeckPalette.sageWash, in: Capsule())
            }
            Button(action: onEdit) {
                Image(systemName: "pencil")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ResoDeckPalette.secondaryInk)
                    .padding(7)
                    .background(ResoDeckPalette.cream, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit \(item.title)")
        }
        .padding(.vertical, 5)
        .fontDesign(.rounded)
    }
}
