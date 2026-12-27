import SwiftData
import SwiftUI

struct ResoDeckAppRoot: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("resodeck.appearance") private var appearance = "system"
    @State private var container: ModelContainer?
    @State private var startupError: String?
    @State private var isShowingSyncAccount = false
    @StateObject private var authManager = SupabaseAuthManager()
    @StateObject private var syncEngine = SupabaseSyncEngine()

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
                VStack(spacing: 0) {
                    SupabaseSyncBanner(
                        authManager: authManager,
                        syncEngine: syncEngine,
                        onTap: { isShowingSyncAccount = true }
                    )
                    ResoDeckHomeView()
                }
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
        .background(ResoDeckPalette.cream.ignoresSafeArea())
        .preferredColorScheme(preferredColorScheme)
        .sheet(isPresented: $isShowingSyncAccount) {
            SupabaseAccountView(authManager: authManager)
        }
        .task {
            await authManager.restoreSession()
        }
        .onChange(of: authManager.userID) { _, userID in
            Task {
                guard let userID, let client = authManager.client, let container else {
                    await syncEngine.stop()
                    return
                }
                await syncEngine.start(client: client, userID: userID, container: container)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await syncEngine.synchronize() }
        }
    }

    private var preferredColorScheme: ColorScheme? {
        switch appearance {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }
}
