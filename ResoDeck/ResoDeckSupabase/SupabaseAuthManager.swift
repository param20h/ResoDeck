import Combine
import Foundation
import Supabase

@MainActor
final class SupabaseAuthManager: ObservableObject {
    @Published private(set) var userID: UUID?
    @Published private(set) var email: String?
    @Published private(set) var isWaitingForCode = false
    @Published private(set) var isWorking = false
    @Published private(set) var message: String?
    @Published private(set) var lastUsedPasswordSignIn = false

    let client: SupabaseClient?
    let configurationIssue: String?

    var isConfigured: Bool { client != nil }

    init() {
        let rawURL = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String
        let rawKey = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_PUBLISHABLE_KEY") as? String
        let urlString = rawURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let publishableKey = rawKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !urlString.isEmpty,
              !publishableKey.isEmpty,
              !urlString.contains("$("),
              !publishableKey.contains("$("),
              !urlString.localizedCaseInsensitiveContains("YOUR_PROJECT"),
              !publishableKey.localizedCaseInsensitiveContains("YOUR_SUPABASE"),
              let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              ["https", "http"].contains(scheme),
              url.host != nil else {
            client = nil
            configurationIssue = "Set SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY in the local xcconfig."
            return
        }

        client = SupabaseClient(supabaseURL: url, supabaseKey: publishableKey)
        configurationIssue = nil
    }

    func restoreSession() async {
        guard let client else { return }
        do {
            let session = try await client.auth.session
            userID = session.user.id
            email = session.user.email
            message = nil
        } catch AuthError.sessionMissing {
            return
        } catch {
            message = "Couldn't restore the Supabase session: \(error.localizedDescription)"
        }
    }

    func sendCode(to enteredEmail: String) async {
        guard let client else {
            message = configurationIssue
            return
        }

        let cleanEmail = enteredEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanEmail.contains("@") else {
            message = "Enter a valid email address."
            return
        }

        isWorking = true
        defer { isWorking = false }
        do {
            try await client.auth.signInWithOTP(email: cleanEmail)
            isWaitingForCode = true
            message = "Enter the one-time code sent to \(cleanEmail)."
        } catch {
            message = "Couldn't send the sign-in code: \(error.localizedDescription)"
        }
    }

    func verifyCode(_ code: String, for enteredEmail: String) async {
        guard let client else {
            message = configurationIssue
            return
        }

        let cleanCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanEmail = enteredEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanCode.isEmpty else {
            message = "Enter the one-time code."
            return
        }

        isWorking = true
        defer { isWorking = false }
        do {
            try await client.auth.verifyOTP(email: cleanEmail, token: cleanCode, type: .email)
            let session = try await client.auth.session
            userID = session.user.id
            email = session.user.email
            isWaitingForCode = false
            lastUsedPasswordSignIn = false
            message = "Signed in. Sync will start shortly."
        } catch {
            message = "Couldn't verify the sign-in code: \(error.localizedDescription)"
        }
    }

    func signInWithPassword(email enteredEmail: String, password: String) async {
        await authenticateWithPassword(email: enteredEmail, password: password, createAccount: false)
    }

    func createAccount(email enteredEmail: String, password: String) async {
        await authenticateWithPassword(email: enteredEmail, password: password, createAccount: true)
    }

    func signOut() async {
        guard let client else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await client.auth.signOut()
            userID = nil
            email = nil
            isWaitingForCode = false
            lastUsedPasswordSignIn = false
            message = "Signed out. Your local data remains on this device."
        } catch {
            message = "Couldn't sign out: \(error.localizedDescription)"
        }
    }

    private func authenticateWithPassword(
        email enteredEmail: String,
        password: String,
        createAccount: Bool
    ) async {
        guard let client else {
            message = configurationIssue
            return
        }
        let cleanEmail = enteredEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanEmail.contains("@"), !password.isEmpty else {
            message = "Enter a valid email address and password."
            return
        }

        isWorking = true
        defer { isWorking = false }
        do {
            if createAccount {
                try await client.auth.signUp(email: cleanEmail, password: password)
                message = "Account created. Verify your email if Supabase requests it, then sign in."
            } else {
                try await client.auth.signIn(email: cleanEmail, password: password)
                let session = try await client.auth.session
                userID = session.user.id
                email = session.user.email
                isWaitingForCode = false
                lastUsedPasswordSignIn = true
                message = "Signed in. Sync will start shortly."
            }
        } catch {
            message = "Couldn't \(createAccount ? "create the account" : "sign in"): \(error.localizedDescription)"
        }
    }
}
