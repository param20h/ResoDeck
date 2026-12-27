import SwiftData
import SwiftUI

struct ChallengeSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let challenge: ChallengeBrief?

    @State private var title: String
    @State private var constraintNote: String
    @State private var alertMessage: String?

    init(challenge: ChallengeBrief?) {
        self.challenge = challenge
        _title = State(initialValue: challenge?.title ?? "BYOA Sprint")
        _constraintNote = State(initialValue: challenge?.constraintNote ?? "Offline-first • 90-min build")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("GDG Jalandhar challenge") {
                    TextField("Challenge name", text: $title)
                    TextField("Prompt or constraint", text: $constraintNote, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ResoDeckPalette.cream)
            .navigationTitle("Set Challenge")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(ResoDeckText.sanitize(title, maxLength: 60).isEmpty)
                        .fontWeight(.semibold)
                }
            }
        }
        .fontDesign(.rounded)
        .presentationDetents([.medium])
        .alert("Couldn't save challenge", isPresented: alertIsPresented) {
            Button("OK", role: .cancel) { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "The challenge could not be saved.")
        }
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )
    }

    private func save() {
        let cleanTitle = ResoDeckText.sanitize(title, maxLength: 60)
        guard !cleanTitle.isEmpty else { return }

        if let challenge {
            challenge.title = cleanTitle
            challenge.constraintNote = ResoDeckText.sanitize(constraintNote, maxLength: 100)
            challenge.updatedAt = .now
            challenge.deletedAt = nil
            challenge.needsSync = true
            challenge.isSampleData = false
        } else {
            modelContext.insert(
                ChallengeBrief(
                    title: cleanTitle,
                    constraintNote: ResoDeckText.sanitize(constraintNote, maxLength: 100)
                )
            )
        }
        do {
            try modelContext.save()
            ResoDeckLocalChange.post()
            dismiss()
        } catch {
            alertMessage = error.localizedDescription
        }
    }
}
