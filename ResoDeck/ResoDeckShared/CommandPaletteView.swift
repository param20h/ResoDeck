import SwiftData
import SwiftUI

struct CommandPaletteView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TrackableItemEntity.updatedAt, order: .reverse)
    private var items: [TrackableItemEntity]

    @State private var query = ""
    @State private var errorMessage: String?

    let onSelect: (TrackableItemEntity) -> Void

    private var matches: [TrackableItemEntity] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return items.filter { $0.deletedAt == nil }.prefix(8).map { $0 } }
        return items.filter {
            $0.deletedAt == nil &&
                ($0.title.localizedCaseInsensitiveContains(text) ||
                 $0.targetNote.localizedCaseInsensitiveContains(text))
        }.prefix(8).map { $0 }
    }

    var body: some View {
        NavigationStack {
            List {
                if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        addItem()
                    } label: {
                        Label("Quick Add: \(NaturalLanguageParser.parse(query).title)", systemImage: "plus.circle.fill")
                            .foregroundStyle(ResoDeckPalette.sage)
                    }
                }

                Section("Search items") {
                    ForEach(matches) { item in
                        Button {
                            dismiss()
                            Task { @MainActor in
                                await Task.yield()
                                onSelect(item)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title)
                                    .foregroundStyle(ResoDeckPalette.charcoal)
                                Text(item.itemCategory.displayName)
                                    .font(.caption)
                                    .foregroundStyle(ResoDeckPalette.secondaryInk)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ResoDeckPalette.cream)
            .searchable(text: $query, prompt: "Search or describe an item")
            .navigationTitle("Command Palette")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Quick Add", isPresented: errorIsPresented) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "The item could not be added.")
            }
        }
        .fontDesign(.rounded)
        .presentationDetents([.medium, .large])
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func addItem() {
        let parsed = NaturalLanguageParser.parse(query)
        let item = TrackableItemEntity(title: parsed.title, category: parsed.category)
        modelContext.insert(item)
        Task { @MainActor in
            do {
                try await ItemOperations.save(
                    item,
                    title: parsed.title,
                    category: parsed.category,
                    targetNote: parsed.targetNote,
                    reminderAt: parsed.reminderAt,
                    recurrenceRule: RecurrenceSchedule.daily,
                    in: modelContext
                )
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
