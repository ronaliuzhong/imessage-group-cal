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
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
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
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .working(let label, _):
            ProgressView(label).frame(maxWidth: .infinity, maxHeight: .infinity)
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
                onStart: { model.beginStart() },
                onLink: { group in Task { await model.link(to: group) } }
            )
        case .reviewInvite(let code):
            ScrollView {
                VStack(spacing: 12) {
                    Text("Join this Coucal group?").font(.headline)
                    SharingNotice()
                    Button("Join group") { Task { await model.confirmInvite(code) } }
                        .buttonStyle(.borderedProminent)
                    Button("Not now") { Task { await model.load() } }
                }
                .padding()
                .frame(maxWidth: .infinity)
            }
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
                onRefresh: { Task { await model.load() } },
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
                footnote: "Saving updates Google Calendar and sends an update to this chat.",
                initialTitle: plan.title,
                initialLocation: plan.location ?? "",
                initialStart: plan.start,
                initialMinutes: Int(plan.end.timeIntervalSince(plan.start) / 60),
                initialRepeat: plan.repeat,
                repeatingEdit: plan.repeats ? .init(isFirstDate: plan.isFirstDate) : nil,
                availability: model.lastAvailability,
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

private struct SignInPanel: View {
    let auth: AuthModel
    let onSignIn: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                BirdMark().frame(width: 144)
                Text("Find time together").font(.headline)
                Text("Connect Google Calendar to share when you’re busy. Your personal event details stay private.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button(action: onSignIn) {
                    if auth.isSigningIn {
                        ProgressView().tint(.white)
                    } else {
                        Text("Sign in with Google")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(CoucalTheme.denim)
                .disabled(auth.isSigningIn)
                if let error = auth.signInError {
                    Text(error).font(.footnote).foregroundStyle(.red)
                }
            }
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .background(CoucalTheme.paper)
    }
}

private struct SharingNotice: View {
    var body: some View {
        Text("Group members can see when you’re free and the start and end times of busy periods. Your personal event titles, locations and notes stay private. Uninstalling Coucal won’t stop sharing. To stop sharing with this group, open the calendar’s ••• menu and choose Leave group.")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
    }
}

private struct StartPanel: View {
    let isOneOnOne: Bool
    let existingGroups: [GroupListItem]
    let onStart: () -> Void
    let onLink: (GroupListItem) -> Void
    @State private var showingGroups = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text(isOneOnOne ? "See when you're both free" : "See when this chat is free")
                    .font(.headline)
                Button(action: onStart) {
                    Text("Start Coucal in this chat").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                if !existingGroups.isEmpty && !showingGroups {
                    Button { showingGroups = true } label: {
                        Label("Link to an existing group", systemImage: "link")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }

                Text("Already invited? Tap the invite in this chat.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                if showingGroups {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Which group is this chat?")
                            .font(.subheadline.weight(.semibold))
                        ForEach(existingGroups) { group in
                            Button { onLink(group) } label: {
                                HStack {
                                    Text(group.name)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Text(group.memberCount == 1 ? "1 member" : "\(group.memberCount) members")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                    Image(systemName: "chevron.right")
                                        .font(.footnote)
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, 10)
                                .padding(.horizontal, 12)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color(uiColor: .secondarySystemBackground)))
                            }
                        }
                    }
                    .padding(.top, 8)
                }
            }
            .padding()
            .frame(maxWidth: .infinity)
        }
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
        VStack(alignment: .leading, spacing: 16) {
            Text("Name this group")
                .font(.title3.bold())
            Text("Leave blank to use “Group chat”. Members see this name on coucal.app.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            TextField("Group Chat Name", text: $name)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit { onStart(groupName) }
            HStack {
                Button("Cancel", action: onCancel)
                Spacer()
                Button("Start and send invite") { onStart(groupName) }
                    .buttonStyle(.borderedProminent)
            }
            Spacer()
        }
        .padding()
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
