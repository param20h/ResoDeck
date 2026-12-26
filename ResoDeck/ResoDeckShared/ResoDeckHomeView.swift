import SwiftData
import SwiftUI

struct ResoDeckHomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrackableItemEntity.updatedAt, order: .reverse)
    private var items: [TrackableItemEntity]
    @Query(sort: \ChallengeBrief.updatedAt, order: .reverse)
    private var challenges: [ChallengeBrief]

    @State private var selectedFilter: ItemFilter = .today
    @State private var searchText = ""
    @State private var activeSheet: DashboardSheet?
    @State private var alertMessage: String?
    @State private var didBootstrap = false

    private var visibleItems: [TrackableItemEntity] {
        let filtered: [TrackableItemEntity]
        switch selectedFilter {
        case .today:
            filtered = items.filter { !$0.isSnoozed }
        case .active:
            filtered = items.filter { !$0.isDoneToday && !$0.isSnoozed }
        case .done:
            filtered = items.filter(\.isDoneToday)
        case .snoozed:
            filtered = items.filter(\.isSnoozed)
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
        challenges.first
    }

    var body: some View {
        TabView {
            dashboard
                .tabItem { Label("Today", systemImage: "checklist") }
            SpendingView()
                .tabItem { Label("Spending", systemImage: "chart.pie") }
        }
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
                    Picker("Filter", selection: $selectedFilter) {
                        ForEach(ItemFilter.allCases) { filter in
                            Text(filter.rawValue).tag(filter)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                }

                Section("Your rhythm") {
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
                                if !item.isDoneToday {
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
                                if !item.isDoneToday {
                                    Button("Snooze 4 hours", systemImage: "clock.arrow.circlepath") {
                                        snooze(item)
                                    }
                                }
                            }
                        }
                        .onDelete(perform: deleteItems)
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
            .navigationTitle("ResoDeck")
            .searchable(text: $searchText, prompt: "Search habits, goals, items")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        activeSheet = .add
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                    .accessibilityLabel("Add a trackable item")
                }
            }
        }
    }

    private var challengeSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 7) {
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
            .padding(14)
            .background(ResoDeckPalette.card, in: RoundedRectangle(cornerRadius: 18))
            .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0))
            .listRowBackground(Color.clear)
        }
    }

    private var summarySection: some View {
        Section {
            HStack(spacing: 15) {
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
                .frame(width: 56, height: 56)

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(completedCount) of \(items.count) done today")
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(ResoDeckPalette.charcoal)
                    Label("Best streak: \(bestStreak) days", systemImage: "flame.fill")
                        .font(.subheadline)
                        .foregroundStyle(ResoDeckPalette.secondaryInk)
                }
                Spacer()
            }
            .padding(14)
            .background(ResoDeckPalette.card, in: RoundedRectangle(cornerRadius: 18))
            .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0))
            .listRowBackground(Color.clear)
        }
    }

    private var completedCount: Int {
        items.filter(\.isDoneToday).count
    }

    private var completionRatio: Double {
        guard !items.isEmpty else { return 0 }
        return Double(completedCount) / Double(items.count)
    }

    private var bestStreak: Int {
        items.map(\.streak).max() ?? 0
    }

    private var reminderRevision: String {
        items.map {
            "\($0.id.uuidString):\($0.isDoneToday):\($0.reminderAt?.timeIntervalSince1970 ?? -1)"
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
        let currentItems = items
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
        }
    }
}

private enum DashboardSheet: Identifiable {
    case add
    case edit(TrackableItemEntity)
    case challenge

    var id: String {
        switch self {
        case .add: "add"
        case .edit(let item): "edit-\(item.id.uuidString)"
        case .challenge: "challenge"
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
                Image(systemName: item.isDoneToday ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.isDoneToday ? ResoDeckPalette.sage : ResoDeckPalette.secondaryInk.opacity(0.6))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isDoneToday ? "Mark incomplete" : "Mark complete")
            #if os(iOS)
                .sensoryFeedback(.success, trigger: item.isDoneToday)
            #endif

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.body.weight(.medium))
                    .strikethrough(item.isDoneToday, color: ResoDeckPalette.secondaryInk)
                    .foregroundStyle(item.isDoneToday ? ResoDeckPalette.secondaryInk : ResoDeckPalette.charcoal)
                HStack(spacing: 8) {
                    Label(item.itemCategory.displayName, systemImage: item.itemCategory.symbol)
                    if !item.targetNote.isEmpty {
                        Text("• \(item.targetNote)")
                    }
                }
                .font(.caption)
                .foregroundStyle(ResoDeckPalette.secondaryInk)
                if let reminderAt = item.reminderAt, reminderAt > .now, !item.isDoneToday {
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
                    .padding(.vertical, 5)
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
