import SwiftUI

struct ContentView: View {
    @State private var store = ItemStore()
    @State private var selectedFilter: ItemFilter = .today
    @State private var searchText = ""
    @State private var showingAddSheet = false
    @State private var showingChallengeSheet = false

    private var visibleItems: [TrackableItem] {
        store.filtered(by: selectedFilter, searchText: searchText)
    }

    var body: some View {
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
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                Section {
                    if visibleItems.isEmpty {
                        ContentUnavailableView(
                            "Nothing here",
                            systemImage: "checkmark.circle",
                            description: Text("Tap + to track a habit, goal, or item.")
                        )
                    } else {
                        ForEach(visibleItems) { item in
                            ItemRowView(item: item) {
                                withAnimation(.spring(duration: 0.25)) {
                                    store.toggleDone(for: item.id)
                                }
                            }
                            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                if !item.isDoneToday {
                                    Button {
                                        withAnimation {
                                            store.snooze(id: item.id, hours: 4)
                                        }
                                    } label: {
                                        Label("Snooze 4h", systemImage: "clock.arrow.circlepath")
                                    }
                                    .tint(.orange)
                                }
                            }
                        }
                        .onDelete { offsets in
                            store.delete(at: offsets, in: visibleItems)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("ResoDeck")
            .searchable(text: $searchText, prompt: "Search habits, goals, items")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Reset Demo") {
                        withAnimation { store.resetDemoData() }
                    }
                    .font(.caption)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) {
                QuickAddSheet { text in
                    withAnimation(.spring(duration: 0.25)) {
                        store.addQuickEntry(text)
                    }
                }
            }
            .sheet(isPresented: $showingChallengeSheet) {
                ChallengeSettingsSheet(challenge: store.challenge) { title, constraintNote in
                    store.updateChallenge(title: title, constraintNote: constraintNote)
                }
            }
        }
    }

    private var challengeSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Label(store.challenge.title, systemImage: "bolt.shield.fill")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("GDG Jalandhar")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                Text(store.challenge.constraintNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack {
                    Spacer()
                    Button("Set Challenge") {
                        showingChallengeSheet = true
                    }
                    .font(.caption.weight(.medium))
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var summarySection: some View {
        Section {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(Color.secondary.opacity(0.2), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: store.completionRatio)
                        .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.spring(duration: 0.35), value: store.completionRatio)
                    Text("\(Int(store.completionRatio * 100))%")
                        .font(.caption.bold())
                        .monospacedDigit()
                }
                .frame(width: 58, height: 58)

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(store.completedTodayCount) of \(store.items.count) done today")
                        .font(.headline)
                        .monospacedDigit()
                    Label("Best streak: \(store.bestStreak) days", systemImage: "flame.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 6)
        }
    }
}

private struct ChallengeSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var constraintNote: String

    let onSave: (String, String) -> Void

    init(challenge: ChallengeBrief, onSave: @escaping (String, String) -> Void) {
        _title = State(initialValue: challenge.title)
        _constraintNote = State(initialValue: challenge.constraintNote)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Challenge") {
                    TextField("Challenge name", text: $title)
                    TextField("Prompt or constraint", text: $constraintNote, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Set Challenge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(title, constraintNote)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct ItemRowView: View {
    let item: TrackableItem
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: item.isDoneToday ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.isDoneToday ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.success, trigger: item.isDoneToday)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.body.weight(.medium))
                    .strikethrough(item.isDoneToday, color: .secondary)
                    .foregroundStyle(item.isDoneToday ? .secondary : .primary)

                HStack(spacing: 8) {
                    Label(item.category.rawValue, systemImage: item.category.symbol)
                    if !item.targetNote.isEmpty {
                        Text("• \(item.targetNote)")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            if item.streak > 0 {
                Text("\(item.streak)d")
                    .font(.caption.bold())
                    .monospacedDigit()
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.12), in: Capsule())
                    .foregroundStyle(Color.accentColor)
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    ContentView()
}
