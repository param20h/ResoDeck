import SwiftUI

struct QuickAddSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var inputText = ""

    let onAdd: (String) -> Void

    private let presets = [
        "Gym push day 45m",
        "Ship portfolio by Jan 15",
        "Pack laptop charger"
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Quick Entry") {
                    TextField("e.g. Read 20 pages, or Ship app by Jan 5", text: $inputText)
                        .submitLabel(.done)
                        .onSubmit(submit)
                }

                Section("Try a preset") {
                    ForEach(presets, id: \.self) { preset in
                        Button {
                            inputText = preset
                        } label: {
                            HStack {
                                Text(preset)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "arrow.up.left")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Add to ResoDeck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: submit)
                        .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func submit() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onAdd(trimmed)
        dismiss()
    }
}
