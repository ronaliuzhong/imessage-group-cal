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
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CoucalTheme.paper.ignoresSafeArea())
        }
        .task { await auth.restore() }
    }
}

private struct SignInView: View {
    let auth: AuthModel
    let onSignIn: () -> Void

    var body: some View {
        GeometryReader { bounds in
            ScrollView {
                VStack(spacing: 18) {
                    Spacer(minLength: 24)
                    BirdMark().frame(maxWidth: 330)
                    Text("Find time together")
                        .font(.system(.largeTitle, design: .serif).bold())
                    Text("See when your group is free, right in Messages.")
                        .font(.title3)
                    Spacer(minLength: 32)
                    Image(systemName: "lock").font(.title2).accessibilityHidden(true)
                    Text("Connect Google Calendar to share when you’re busy. Your personal event details stay private.")
                        .font(.subheadline)
                    Button(action: onSignIn) {
                        HStack {
                            if auth.isSigningIn { ProgressView().tint(.white) }
                            Text("Sign in with Google").font(.headline)
                        }
                        .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(CoucalTheme.denim)
                    .disabled(auth.isSigningIn)
                    if let error = auth.signInError {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                    Link("Privacy policy", destination: Config.privacyPolicyURL)
                        .padding(.vertical, 10)
                }
                .multilineTextAlignment(.center)
                .padding(24)
                .frame(minHeight: bounds.size.height)
            }
        }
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

    @State private var showingAccount = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BirdMark().frame(width: 160)
                if me.calendarConnected {
                    Label("Calendar connected", systemImage: "checkmark")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(CoucalTheme.sand, in: Capsule())
                } else {
                    Label("Google Calendar not connected. Sign out and sign in again.", systemImage: "exclamationmark.triangle")
                }
                Text("Meet in Messages")
                    .font(.system(.largeTitle, design: .serif).bold())
                    .padding(.vertical, 8)
                HowToStep(number: 1, text: "Open a chat with a friend or group in Messages.")
                HowToStep(number: 2, text: "Tap + beside the message field.")
                HowToStep(number: 3, text: "Choose Coucal. Scroll down or tap More if you don’t see it.")
                Button(action: openMessages) {
                    Text("Open Messages").font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(CoucalTheme.denim)
                .padding(.top, 12)
                Button("Account settings") { showingAccount = true }
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding(22)
        }
        .sheet(isPresented: $showingAccount) {
            NavigationStack {
                Form {
                    Section("Signed in as") {
                        Text(me.user.name).font(.headline)
                        Text(me.user.email)
                    }
                    Section {
                        DisclosureGroup("Before uninstalling Coucal") {
                            Text("Uninstalling Coucal leaves your groups and availability sharing active. To stop sharing, open Coucal in each group chat, tap ••• on the calendar, and choose Leave group.")
                        }
                        Link("Privacy policy", destination: Config.privacyPolicyURL)
                        Button("Sign out", action: onSignOut)
                        Button("Delete account", role: .destructive) { confirmingDelete = true }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(CoucalTheme.paper)
                .navigationTitle("Account settings")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showingAccount = false }
                    }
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
        }
        .alert("Open Messages manually", isPresented: $messagesUnavailable) {
            Button("OK") {}
        } message: {
            Text("Open an existing conversation, tap + and choose Coucal.")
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
        HStack(spacing: 16) {
            Text("\(number)")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(Circle().fill(CoucalTheme.denim))
            Text(text).font(.body.weight(.medium))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(CoucalTheme.sand, in: RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }
}

