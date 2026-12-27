import SwiftUI

struct SupabaseSyncBanner: View {
    @ObservedObject var authManager: SupabaseAuthManager
    @ObservedObject var syncEngine: SupabaseSyncEngine
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                Image(systemName: authManager.userID == nil ? "arrow.triangle.2.circlepath" : "checkmark.icloud")
                    .foregroundStyle(ResoDeckPalette.sage)
                Text(authManager.userID == nil ? "Supabase sync" : (authManager.email ?? "Supabase sync"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ResoDeckPalette.charcoal)
                Spacer(minLength: 4)
                Text(authManager.userID == nil ? "Set up" : syncEngine.status)
                    .font(.caption)
                    .foregroundStyle(ResoDeckPalette.secondaryInk)
                    .lineLimit(1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(ResoDeckPalette.card)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Supabase sync account")
    }
}

struct SupabaseAccountView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var authManager: SupabaseAuthManager

    @State private var email = ""
    @State private var code = ""
    @State private var password = ""
    @State private var usePassword = false

    var body: some View {
        NavigationStack {
            Form {
                if !authManager.isConfigured {
                    Section("Sync setup") {
                        Text(authManager.configurationIssue ?? "Supabase is not configured.")
                        Text("Your app remains local-first until those settings are added.")
                            .foregroundStyle(ResoDeckPalette.secondaryInk)
                    }
                } else if let userID = authManager.userID {
                    Section("Signed in") {
                        LabeledContent("Email", value: authManager.email ?? "—")
                        LabeledContent("Account", value: userID.uuidString)
                        Text("Use this same email on your other device.")
                            .foregroundStyle(ResoDeckPalette.secondaryInk)
                        Button("Sign Out", role: .destructive) {
                            Task {
                                await authManager.signOut()
                                if authManager.userID == nil { dismiss() }
                            }
                        }
                        .disabled(authManager.isWorking)
                    }
                } else {
                    Section("Email sign-in") {
                        TextField("Email address", text: $email)
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                            #endif
                            .disabled(authManager.isWorking)

                        if usePassword {
                            SecureField("Password", text: $password)
                                .disabled(authManager.isWorking)
                            HStack {
                                Button("Sign In with Password") {
                                    Task {
                                        await authManager.signInWithPassword(email: email, password: password)
                                    }
                                }
                                .disabled(authManager.isWorking)
                                Button("Create Account") {
                                    Task {
                                        await authManager.createAccount(email: email, password: password)
                                    }
                                }
                                .disabled(authManager.isWorking)
                            }
                        } else if authManager.isWaitingForCode {
                            TextField("One-time code", text: $code)
                                #if os(iOS)
                                .keyboardType(.numberPad)
                                #endif
                                .disabled(authManager.isWorking)
                            Button("Verify Code") {
                                Task { await authManager.verifyCode(code, for: email) }
                            }
                            .disabled(authManager.isWorking || code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        } else {
                            Button("Send Sign-in Code") {
                                Task { await authManager.sendCode(to: email) }
                            }
                            .disabled(authManager.isWorking || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            Button("Use Email and Password") {
                                usePassword = true
                            }
                            .disabled(authManager.isWorking)
                        }
                    }
                }

                if let message = authManager.message {
                    Section {
                        Text(message)
                            .foregroundStyle(ResoDeckPalette.secondaryInk)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ResoDeckPalette.cream)
            .fontDesign(.rounded)
            .navigationTitle("Sync")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
