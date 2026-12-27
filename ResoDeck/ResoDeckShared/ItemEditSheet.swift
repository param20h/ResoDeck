import SwiftData
import SwiftUI

struct ItemEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable private var item: TrackableItemEntity

    @State private var title: String
    @State private var category: ItemCategory
    @State private var targetNote: String
    @State private var recurrenceRule: String
    @State private var hasReminder: Bool
    @State private var reminderAt: Date
    @State private var alertMessage: String?

    init(item: TrackableItemEntity) {
        self.item = item
        _title = State(initialValue: item.title)
        _category = State(initialValue: item.itemCategory)
        _targetNote = State(initialValue: item.targetNote)
        _recurrenceRule = State(initialValue: item.recurrenceRule)
        let activeReminder = item.reminderAt.flatMap { $0 > .now ? $0 : nil }
        _hasReminder = State(initialValue: activeReminder != nil)
        _reminderAt = State(initialValue: activeReminder ?? .now.addingTimeInterval(60 * 60))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Trackable item") {
                    TextField("Title", text: $title)
                    Picker("Category", selection: $category) {
                        ForEach(ItemCategory.allCases) { value in
                            Label(value.displayName, systemImage: value.symbol).tag(value)
                        }
                    }
                    TextField("Target or note", text: $targetNote)
                }
                Section("Schedule") {
                    RecurrencePicker(selection: $recurrenceRule)
                }
                reminderSection
            }
            .scrollContentBackground(.hidden)
            .background(ResoDeckPalette.cream)
            .navigationTitle("Edit item")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(ResoDeckText.sanitize(title, maxLength: 120).isEmpty)
                        .fontWeight(.semibold)
                }
            }
        }
        .fontDesign(.rounded)
        .presentationDetents([.medium, .large])
        .alert("ResoDeck update", isPresented: alertIsPresented) {
            Button("OK", role: .cancel) { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "The item could not be updated.")
        }
    }

    private var reminderSection: some View {
        Section("Reminder") {
            Toggle("Remind me", isOn: $hasReminder)
                .tint(ResoDeckPalette.sage)
            if hasReminder {
                DatePicker(
                    "Date and time",
                    selection: $reminderAt,
                    in: Date.now...,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .tint(ResoDeckPalette.sage)
            }
        }
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )
    }

    private func save() {
        Task { @MainActor in
            do {
                try await ItemOperations.save(
                    item,
                    title: title,
                    category: category,
                    targetNote: targetNote,
                    reminderAt: hasReminder ? reminderAt : nil,
                    recurrenceRule: recurrenceRule,
                    in: modelContext
                )
                dismiss()
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }
}
