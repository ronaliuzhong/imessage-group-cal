import OSLog
import AuthenticationServices
import SwiftUI

/// Everything Coucal shows inside a chat. Most people only ever use Group
/// Cal here, so they sign in here too (the app and the extension share the
/// saved sign-in).
struct MessagesRootView: View {
    let model: ChatModel
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession

    var body: some View {
        switch model.auth.state {
        case .loading:
            OpeningProgress { model.retryOpening() }
        case .signedOut:
            SignInPanel(auth: model.auth) {
                Task { await model.signIn(using: webAuthenticationSession) }
            }
        case .unreachable(let message):
            Problem(title: "Can't reach Coucal", message: message) {
                Task { await model.activateAgain() }
            }
        case .signedIn:
            VStack(spacing: 0) {
                if let error = model.updateError, showsUpdateFallback {
                    VStack(spacing: 4) {
                        Text(error).font(.footnote)
                        Button("Add update to message") { Task { await model.shareUpdate() } }
                    }
                    .multilineTextAlignment(.center)
                    .padding(8)
                }
                chatScreen
            }
        }
    }

    private var showsUpdateFallback: Bool {
        switch model.screen {
        case .plan, .cancelled: true
        default: false
        }
    }

    @ViewBuilder private var chatScreen: some View {
        switch model.screen {
        case .loading:
            OpeningProgress { model.retryOpening() }
        case .working(let label, _):
            ProgressView(label).frame(maxWidth: .infinity, maxHeight: .infinity)
        case .inviteDeliveryFailed(let group):
            ScrollView {
                VStack(spacing: 12) {
                    Text("Invite couldn’t be sent").font(.headline)
                    Text("Your group is saved.")
                    Button("Retry sending") { Task { await model.sendInvite(for: group) } }
                        .buttonStyle(GroupActionStyle())
                    Button("Back to calendar") { Task { await model.load() } }
                }
                .padding()
            }
            .modifier(ExtensionAppearance())
        case .proposalDeliveryFailed(let plan):
            ScrollView {
                VStack(spacing: 10) {
                    Text("“\(plan.title)” saved").font(.headline)
                    Text("Messages couldn’t send the invitation.")
                    Button("Retry sending") { Task { await model.retryProposalDelivery() } }
                        .buttonStyle(.borderedProminent)
                    Button("Back to calendar") { Task { await model.backToCalendar() } }
                }
                .multilineTextAlignment(.center)
                .padding()
            }
        case .start:
            StartPanel(
                isOneOnOne: model.isOneOnOne,
                existingGroups: model.existingGroups,
                groupLookupFailed: model.groupLookupFailed,
                retryGroups: { Task { await model.load() } },
                onStart: { model.beginStart() },
                onLink: { group in Task { await model.link(to: group) } }
            )
        case .reviewInvite(let code):
            ScrollView {
                VStack(spacing: 12) {
                    Text("Join this Coucal group?").font(.headline)
                    SharingNotice()
                    Button("Join group") { Task { await model.confirmInvite(code) } }
                        .buttonStyle(GroupActionStyle())
                    Button("Not now") { Task { await model.load() } }
                }
                .padding()
                .frame(maxWidth: .infinity)
            }
            .modifier(ExtensionAppearance())
        case .naming:
            NameGroupForm(
                onStart: { name in Task { await model.startGroup(named: name) } },
                onCancel: { model.cancelStart() }
            )
        case .pickingDate:
            JumpToDateView(draft: model.selectedDay) { date in
                Task { await model.finishDatePicker(date) }
            }
        case .glance(let availability):
            GlanceView(
                availability: availability,
                participantCount: model.participantCount,
                span: model.span,
                range: model.range,
                canGoBack: model.canGoBack,
                isChangingRange: model.isChangingRange,
                onSpan: { span in Task { await model.setSpan(span) } },
                onMove: { step in Task { await model.move(by: step) } },
                onPickDate: { model.beginDatePicker() }, onJump: { date in Task { await model.jump(to: date) } },
                onInvite: { Task { await model.sendInvite(for: availability.group) } },
                onRefresh: { Task { await model.refreshCalendar() } },
                onPropose: { start, minutes in model.beginProposal(at: start, minutes: minutes) },
                onOpenPlan: { code, date in Task { await model.openPlan(shareCode: code, date: date) } },
                onLeave: { Task { await model.leaveGroup(availability.group.id) } },
                onSignOut: { Task { await model.auth.signOut() } },
                onDeleteAccount: { await model.auth.deleteAccount() }
            )
        case .proposing(let start, let minutes):
            ProposeForm(
                initialStart: start,
                initialMinutes: minutes,
                availability: model.lastAvailability,
                onSend: { draft, _ in Task { await model.sendProposal(draft) } },
                onCancel: { model.cancelProposal() }
            )
        case .unavailableDate:
            VStack(spacing: 12) {
                Text("This date has changed or been cancelled.")
                Button("Back to calendar") { Task { await model.backToCalendar() } }
            }
            .multilineTextAlignment(.center)
            .padding()
        case .plan(let plan):
            PlanView(
                plan: plan,
                isAnswering: model.isAnswering,
                onAnswer: { response, justThisDate in Task { await model.answer(response, justThisDate: justThisDate) } },
                onBack: { Task { await model.backToCalendar() } },
                onEdit: { model.beginEdit() },
                onCancelPlan: { scope in Task { await model.cancelPlan(scope: scope) } },
                onOpenURL: { model.openURL($0) },
                onSetColor: { color in Task { await model.setPlanColor(color) } }
            )
        case .cancelled(let plan, let scope, let receipt, let error):
            CancellationView(
                title: plan.title, scope: scope, expiresAt: receipt.expiresAt, error: error,
                onUndo: { Task { await model.undoCancellation() } },
                onBack: { Task { await model.backToCalendar() } }
            )
        case .editing(let plan):
            ProposeForm(
                heading: "Edit plan",
                submitLabel: "Save",
                footnote: "Saving sends an update to this chat and requests a Google Calendar sync.",
                initialTitle: plan.title,
                initialLocation: plan.location ?? "",
                initialStart: plan.start,
                initialMinutes: Int(plan.end.timeIntervalSince(plan.start) / 60),
                initialRepeat: plan.repeat,
                repeatingEdit: plan.repeats ? .init(isFirstDate: plan.isFirstDate) : nil,
                availability: nil,
                originalPlan: plan,
                onSend: { draft, scope in Task { await model.saveEdit(draft, scope: scope) } },
                onCancel: { model.cancelEdit() }
            )
        case .problem(let message):
            Problem(title: "Something went wrong", message: message) {
                Task { await model.load() }
            }
        }
    }
}

/// Only offer retry during reads, never while sending or changing a plan.
private struct OpeningProgress: View {
    let retry: () -> Void
    @State private var slow = false
    @State private var attempt = 0

    var body: some View {
        VStack(spacing: 12) {
            ProgressView("Opening Coucal…")
            if slow {
                Text("Taking longer than usual.").font(.footnote)
                Button("Try again") {
                    slow = false
                    attempt += 1
                    retry()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(ExtensionAppearance())
        .task(id: attempt) {
            startupLog.notice("Opening view started")
            do {
                try await Task.sleep(for: .seconds(8))
                slow = true
            } catch { return }
        }
    }
}

private struct SignInPanel: View {
    let auth: AuthModel
    let onSignIn: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                BirdMark().frame(width: 144)
                Text("See when everyone’s free.").font(.headline)
                Button(action: onSignIn) {
                    HStack {
                        if auth.isSigningIn { ProgressView() }
                        Text("Sign in with Google")
                    }
                }
                .buttonStyle(GroupActionStyle())
                .disabled(auth.isSigningIn)
                Text("Your personal event details stay private.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let error = auth.signInError {
                    Text(error).font(.footnote).foregroundStyle(.red)
                }
            }
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .modifier(ExtensionAppearance())
    }
}

struct ExtensionAppearance: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .background(Color(hex: scheme == .dark ? "#192129" : "#FAF8F4"))
            .tint(Color(hex: scheme == .dark ? "#96B3C9" : "#773F25"))
    }
}

struct GroupActionStyle: ButtonStyle {
    var outlined = false
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        let ink = Color(hex: scheme == .dark ? "#192129" : "#FFFFFF")
        return configuration.label
            .font(.body.weight(.medium))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(outlined ? AnyShapeStyle(.tint) : AnyShapeStyle(ink))
            .background { if !outlined { shape.fill(.tint) } }
            .overlay { if outlined { shape.strokeBorder(.tint, lineWidth: 1) } }
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

private struct SharingNotice: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Members see when you’re free and when busy periods start and end. Event titles, locations and notes stay private.")
            Text("To stop sharing, choose Leave group in the calendar’s ••• menu. Deleting the app won’t stop sharing.")
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
}

private struct StartPanel: View {
    let isOneOnOne: Bool
    let existingGroups: [GroupListItem]
    let groupLookupFailed: Bool
    let retryGroups: () -> Void
    let onStart: () -> Void
    let onLink: (GroupListItem) -> Void
    @State private var showingGroups = false

    var body: some View {
        Group {
            if showingGroups {
                groupPicker
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        Text(isOneOnOne ? "See when you’re both free" : "See when everyone’s free")
                            .font(.headline)
                        Button(isOneOnOne ? "Start Coucal & send invite" : "Start Coucal in this chat", action: onStart)
                            .buttonStyle(GroupActionStyle())
                        if groupLookupFailed {
                            Text("Couldn’t load your existing groups.").font(.footnote)
                            Button("Try again", action: retryGroups)
                                .buttonStyle(GroupActionStyle(outlined: true))
                        } else if !existingGroups.isEmpty {
                            Button { showingGroups = true } label: {
                                Label("Link an existing group", systemImage: "link")
                            }
                            .buttonStyle(GroupActionStyle(outlined: true))
                        }
                        Text("Already invited? Tap the Coucal invite bubble in your conversation.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    .padding()
                }
            }
        }
        .modifier(ExtensionAppearance())
    }

    private var groupPicker: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { showingGroups = false } label: {
                Label("Back", systemImage: "chevron.left").frame(minHeight: 44)
            }
            Text("Link an existing group").font(.headline)
            Text("Which group belongs to this chat?")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(existingGroups) { group in
                        Button { onLink(group) } label: {
                            HStack {
                                Text(group.name).multilineTextAlignment(.leading)
                                Spacer()
                                Text(group.memberCount == 1 ? "1 member" : "\(group.memberCount) members")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 6)
                            .frame(minHeight: 46)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Divider()
                    }
                }
            }
        }
        .padding(.horizontal)
    }
}

private struct NameGroupForm: View {
    let onStart: (String) -> Void
    let onCancel: () -> Void
    @State private var name = ""
    @FocusState private var focused: Bool

    private var groupName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Group chat" : trimmed
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button("Cancel", action: onCancel).frame(minHeight: 44)
                Text("Name this group").font(.title3.weight(.semibold))
                TextField("Group Chat Name", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit { focused = false }
                Text("Leave blank to use “Group chat”. Members see this name on coucal.app.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                SharingNotice()
                Button("Start group & send invite") { onStart(groupName) }
                    .buttonStyle(GroupActionStyle())
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .scrollDismissesKeyboard(.interactively)
        .modifier(ExtensionAppearance())
        .onAppear { focused = true }
    }
}

private struct Problem: View {
    let title: String
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text(title).font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Try again", action: onRetry)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
