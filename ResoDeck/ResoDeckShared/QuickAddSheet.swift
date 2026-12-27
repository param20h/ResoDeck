import SwiftData
import SwiftUI

struct QuickAddSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var inputText = ""
    @State private var hasReminder = false
    @State private var reminderAt = Date.now.addingTimeInterval(60 * 60)
    @State private var recurrenceRule = RecurrenceSchedule.daily
    @State private var pendingItem: TrackableItemEntity?
    @State private var alertMessage: String?

    private let presets = [
        "Gym push day 45m",
        "Ship portfolio by Jan 15",
        "Pack laptop charger"
    ]

    private var parsedEntry: ParsedTrackableItem {
        NaturalLanguageParser.parse(inputText)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Quick entry") {
                    TextField("e.g. Read 20 pages or Ship app by Jan 5", text: $inputText, axis: .vertical)
                        .lineLimit(1...3)
                        .submitLabel(.done)
                        .onChange(of: inputText) { _, value in
                            if let parsedReminder = NaturalLanguageParser.parse(value).reminderAt {
                                reminderAt = parsedReminder
                                hasReminder = true
                            }
                        }
                    if !parsedEntry.title.isEmpty {
                        Label(
                            "\(parsedEntry.category.displayName)\(parsedEntry.targetNote.isEmpty ? "" : " • \(parsedEntry.targetNote)")",
                            systemImage: parsedEntry.category.symbol
                        )
                        .font(.caption)
                        .foregroundStyle(ResoDeckPalette.secondaryInk)
                    }
                }

                Section("Try a preset") {
                    ForEach(presets, id: \.self) { preset in
                        Button(preset) { inputText = preset }
                            .foregroundStyle(ResoDeckPalette.charcoal)
                    }
                }

                recurrenceSection
                reminderSection
            }
            .scrollContentBackground(.hidden)
            .background(ResoDeckPalette.cream)
            .navigationTitle("Add to ResoDeck")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: save)
                        .disabled(parsedEntry.title.isEmpty)
                        .fontWeight(.semibold)
                }
            }
        }
        .fontDesign(.rounded)
        .presentationDetents([.medium, .large])
        .alert("ResoDeck update", isPresented: alertIsPresented) {
            Button("OK", role: .cancel) { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "The item could not be saved.")
        }
    }

    private var recurrenceSection: some View {
        Section("Schedule") {
            RecurrencePicker(selection: $recurrenceRule)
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
                let item: TrackableItemEntity
                if let pendingItem {
                    item = pendingItem
                } else {
                    item = TrackableItemEntity(
                        title: parsedEntry.title,
                        category: parsedEntry.category,
                        targetNote: parsedEntry.targetNote
                    )
                    modelContext.insert(item)
                    pendingItem = item
                }
                try await ItemOperations.save(
                    item,
                    title: parsedEntry.title,
                    category: parsedEntry.category,
                    targetNote: parsedEntry.targetNote,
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
