import SwiftData
import SwiftUI

struct ResoDeckAppRoot: View {
    @State private var container: ModelContainer?
    @State private var startupError: String?

    init() {
        do {
            _container = State(initialValue: try ResoDeckPersistence.makeContainer())
            _startupError = State(initialValue: nil)
        } catch {
            _container = State(initialValue: nil)
            _startupError = State(initialValue: error.localizedDescription)
        }
    }

    var body: some View {
        Group {
            if let container {
                ResoDeckHomeView()
                    .modelContainer(container)
            } else {
                ContentUnavailableView(
                    "ResoDeck couldn't start",
                    systemImage: "externaldrive.badge.exclamationmark",
                    description: Text(startupError ?? "The local database couldn't be opened.")
                )
                .fontDesign(.rounded)
                .background(ResoDeckPalette.cream.ignoresSafeArea())
            }
        }
    }
}
