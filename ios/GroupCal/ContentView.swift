import AuthenticationServices
import SwiftUI

/// The home-screen app. Deliberately minimal (see ROADMAP.md): for now it
/// signs you in and shows whether your calendar is connected.
struct ContentView: View {
    @State private var auth = AuthModel()
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession

    var body: some View {
        NavigationStack {
            Group {
                switch auth.state {
                case .loading:
                    ProgressView()
                case .signedOut:
                    SignInView(auth: auth) {
                        Task { await auth.signIn(using: webAuthenticationSession) }
                    }
                case .signedIn(let me):
                    SignedInView(
                        me: me,
                        onSignOut: { Task { await auth.signOut() } },
                        onDeleteAccount: { await auth.deleteAccount() }
                    )
                case .unreachable(let message):
                    ContentUnavailableView {
                        Label("Can't reach Coucal", systemImage: "wifi.slash")
                    } description: {
                        Text(message)
                    } actions: {
                        Button("Try again") { Task { await auth.restore() } }
                    }
                }
            }
            .navigationTitle("Coucal")
        }
        .task { await auth.restore() }
    }
}

private struct SignInView: View {
    let auth: AuthModel
    let onSignIn: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            BirdMark()
                .frame(width: 150)
            Text("See when your group is free")
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text("Connect your Google Calendar. Coucal sees only when you're busy, not what your events are.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            Button(action: onSignIn) {
                Group {
                    if auth.isSigningIn {
                        ProgressView()
                    } else {
                        Text("Sign in with Google")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(auth.isSigningIn)
            if let error = auth.signInError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
            Link("Privacy policy", destination: Config.privacyPolicyURL)
                .font(.footnote)
        }
        .padding(24)
    }
}

private struct SignedInView: View {
    let me: Me
    let onSignOut: () -> Void
    /// Returns an error message if deleting didn't work.
    let onDeleteAccount: () async -> String?

    @State private var messagesUnavailable = false
    @State private var confirmingDelete = false
    @State private var deleteError: String?
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            // Coucal lives in Messages; this app is mostly the way in.
            Section("Use Coucal in Messages") {
                HowToStep(number: 1, text: "Open an existing iMessage conversation with a friend or group.")
                HowToStep(number: 2, text: "Tap + beside the message field to see your iMessage apps.")
                HowToStep(number: 3, text: "Choose Coucal. Scroll down or tap More if you don’t see it.")
                Button {
                    openMessages()
                } label: {
                    Label("Open Messages", systemImage: "message.fill")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .listRowSeparator(.hidden)
            }
            Section("Signed in as") {
                LabeledContent(me.user.name, value: me.user.email)
            }
            Section {
                if me.calendarConnected {
                    Label("Google Calendar connected", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Label("Google Calendar not connected. Sign out and sign in again.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
            Section {
                DisclosureGroup("Before uninstalling Coucal") {
                    Text("Uninstalling Coucal leaves your groups and availability sharing active. To stop sharing, open Coucal in each group chat, tap ••• on the calendar, and choose Leave group.")
                        .font(.subheadline)
                }
                Link("Privacy policy", destination: Config.privacyPolicyURL)
                Button("Sign out", action: onSignOut)
                Button("Delete account", role: .destructive) { confirmingDelete = true }
            }
        }
        .alert("Open Messages manually", isPresented: $messagesUnavailable) {
            Button("OK") {}
        } message: {
            Text("Open an existing conversation, tap + and choose Coucal.")
        }
        .confirmationDialog("Delete your Coucal account?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete account", role: .destructive) {
                Task { deleteError = await onDeleteAccount() }
            }
        } message: {
            Text(DeleteAccount.explanation)
        }
        .alert("Couldn't delete your account", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
            Button("OK") {}
        } message: {
            Text(deleteError ?? "")
        }
    }

    // sms: can open a blank composer. It cannot request the conversation list.
    private func openMessages() {
        openURL(URL(string: "sms:")!) { accepted in
            if !accepted { messagesUnavailable = true }
        }
    }
}

#Preview {
    ContentView()
}

/// One numbered step of "Use Coucal in Messages".
private struct HowToStep: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.footnote.bold())
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.green))
            Text(text)
        }
        .padding(.vertical, 2)
    }
}

