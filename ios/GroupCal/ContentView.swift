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

private enum OnboardingLayout {
    static let inset: CGFloat = 24
    static let logoWidth: CGFloat = 178
}

private struct SignInView: View {
    let auth: AuthModel
    let onSignIn: () -> Void

    @State private var note = ["picnic?", "coffee?", "boba?", "dinner?"].randomElement() ?? "picnic?"

    var body: some View {
        GeometryReader { bounds in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    BirdMark().frame(width: OnboardingLayout.logoWidth)
                    Spacer(minLength: 4)
                        .frame(maxHeight: 12)
                    OnboardingHeading(text: "Let’s find\na day.")
                    CalendarSketch(note: note)
                        .padding(.vertical, max(0, min(24, (bounds.size.height - 650) / 5)))
                    Text("Sync Google Calendars and propose plans in iMessage.")
                        .font(.body)
                        .lineSpacing(3)
                    Spacer(minLength: 18)
                    Text("Your event details stay private.")
                        .font(.footnote)
                        .foregroundStyle(.primary.opacity(0.7))
                        .frame(maxWidth: .infinity)
                    Button(action: onSignIn) {
                        HStack {
                            if auth.isSigningIn { ProgressView().tint(.white) }
                            Text("Sign in with Google").font(.headline)
                        }
                        .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(OnboardingAction())
                    .disabled(auth.isSigningIn)
                    if let error = auth.signInError {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                    Link("Privacy policy", destination: Config.privacyPolicyURL)
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .padding(OnboardingLayout.inset)
                .frame(maxWidth: .infinity, minHeight: bounds.size.height, alignment: .topLeading)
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
        GeometryReader { bounds in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    BirdMark().frame(width: OnboardingLayout.logoWidth)
                    if me.calendarConnected {
                        Label("Calendar connected", systemImage: "checkmark")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Label("Google Calendar isn’t connected. Open Account settings, sign out, then sign in again.", systemImage: "exclamationmark.triangle")
                            .font(.subheadline)
                    }
                    OnboardingHeading(text: "Let’s make plans.")
                        .padding(.top, 14)
                    Spacer(minLength: 0)
                    MessagesSketch()
                    Spacer(minLength: 0)
                    HowToStep(number: 1, text: "Open a conversation in Messages.")
                    HowToStep(number: 2, text: "Tap + beside the text field.")
                    HowToStep(number: 3, text: "Select Coucal from the app list.",
                              hint: "Scroll down or tap More if needed.")
                    Spacer(minLength: 0)
                    Button("Open Messages", action: openMessages)
                        .buttonStyle(OnboardingAction())
                        .padding(.bottom, 2)
                    Button("Account settings") { showingAccount = true }
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .padding(OnboardingLayout.inset)
                .frame(maxWidth: .infinity, minHeight: bounds.size.height, alignment: .topLeading)
            }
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

private struct OnboardingHeading: View {
    let text: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Text(text)
            .font(.custom("Georgia", size: 44, relativeTo: .largeTitle))
            .foregroundStyle(scheme == .dark ? Color(hex: "#F9EEDD") : Color(hex: "#472E24"))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct OnboardingAction: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Color(hex: "#224A63"), in: RoundedRectangle(cornerRadius: 12))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

private struct HowToStep: View {
    let number: Int
    let text: String
    var hint: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(number).").font(.headline).foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 4) {
                Text(text).font(.subheadline)
                if let hint {
                    Text(hint).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Decorative marks stay at illustration scale. The instructions below use Dynamic Type.
private struct CalendarSketch: View {
    let note: String

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Spacer().frame(width: 30)
                ForEach(0..<7) { index in
                    VStack(spacing: 0) {
                        Text(["M", "T", "W", "T", "F", "S", "S"][index]).frame(height: 29)
                        Rectangle().frame(height: 1)
                        Text(String(12 + index)).frame(height: 34)
                            .overlay { if index == 5 { PenCircle() } }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .font(.system(size: 14, weight: .medium))
            .overlay(alignment: .leading) { PerchedBird().offset(x: -8, y: -5) }
            .padding(.top, 25)
            Text(note).sketchNote().frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 10)
        }
        .padding(.bottom, 8)
        .accessibilityHidden(true)
    }
}

private struct MessagesSketch: View {
    var body: some View {
        VStack(spacing: 4) {
            Text("When are you free?")
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(CoucalTheme.sand, in: Capsule())
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("Let me check!")
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(CoucalTheme.denim, in: Capsule())
                .frame(maxWidth: .infinity, alignment: .trailing)
            HStack(spacing: 12) {
                Image(systemName: "plus").font(.system(size: 21))
                    .frame(width: 36, height: 36)
                    .background(.quaternary, in: Circle())
                    .overlay { PenCircle().scaleEffect(1.3) }
                HStack {
                    Text("iMessage")
                    Spacer()
                    Image(systemName: "mic")
                }
                .font(.system(size: 16))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .frame(height: 39)
                .overlay(Capsule().stroke(.secondary, lineWidth: 1))
                .overlay(alignment: .topTrailing) {
                    PerchedBird().scaleEffect(x: -1, y: 1).offset(x: -28, y: -51)
                }
            }
            .padding(.top, 54)
            .overlay(alignment: .topLeading) {
                Path { path in
                    path.move(to: CGPoint(x: 42, y: 13))
                    path.addQuadCurve(to: CGPoint(x: 17, y: 43), control: CGPoint(x: 18, y: 18))
                    path.addLines([CGPoint(x: 10, y: 33), CGPoint(x: 17, y: 43), CGPoint(x: 26, y: 35)])
                }
                .stroke(.tint, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }
            .overlay(alignment: .topLeading) {
                HStack(spacing: 3) {
                    Text("find").sketchNote()
                    Image("CoucalIcon")
                        .resizable()
                        .frame(width: 38, height: 38)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                    Text("!").sketchNote()
                }
                .padding(.leading, 48)
            }
        }
        .font(.system(size: 16))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private extension Text {
    func sketchNote() -> some View {
        self.font(.custom("Noteworthy-Bold", fixedSize: 21))
            .foregroundStyle(.tint)
            .rotationEffect(.degrees(-6))
    }
}

private struct PenCircle: View {
    var body: some View {
        Ellipse().stroke(Color(hex: "#CE4737"), lineWidth: 1.6)
            .frame(width: 33, height: 36)
            .rotationEffect(.degrees(-14))
    }
}

private struct PerchedBird: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, _ in
            let ink = Color(hex: scheme == .dark ? "#8DB2CA" : "#173347")
            func line(_ x: CGFloat, _ y: CGFloat, _ dx: CGFloat, _ dy: CGFloat, _ width: CGFloat) {
                var path = Path()
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: dx, y: dy))
                context.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            line(20, 37, 7, 90, 5)
            line(24, 37, 14, 85, 3)
            line(22, 36, 24, 51, 1.5)
            line(26, 36, 31, 51, 1.5)
            line(39, 11, 48, 13, 2)
            context.fill(Path(ellipseIn: CGRect(x: 22, y: 2, width: 21, height: 21)), with: .color(ink))
            var body = Path()
            body.move(to: CGPoint(x: 24, y: 9))
            body.addQuadCurve(to: CGPoint(x: 8, y: 49), control: CGPoint(x: 12, y: 29))
            body.addQuadCurve(to: CGPoint(x: 41, y: 16), control: CGPoint(x: 31, y: 48))
            body.closeSubpath()
            context.fill(body, with: .color(ink))
            var wing = Path()
            wing.move(to: CGPoint(x: 2, y: 51))
            wing.addCurve(to: CGPoint(x: 26, y: 22), control1: CGPoint(x: 6, y: 41), control2: CGPoint(x: 19, y: 13))
            wing.addQuadCurve(to: CGPoint(x: 2, y: 51), control: CGPoint(x: 31, y: 29))
            context.fill(wing, with: .color(Color(hex: "#AA552D")))
            context.fill(Path(ellipseIn: CGRect(x: 34, y: 8, width: 4, height: 4)), with: .color(.red))
        }
        .frame(width: 50, height: 94)
    }
}
