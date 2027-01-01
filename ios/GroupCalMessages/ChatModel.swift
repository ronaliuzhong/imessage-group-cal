import AuthenticationServices
import Messages
import Observation
import SwiftUI

/// What Coucal shows in one chat, and the actions behind it.
///
/// A chat becomes a group when someone taps "Start Coucal in this chat":
/// that creates the group and puts an invite bubble in the chat. Everyone else
/// reviews the invite before joining. After that, opening Coucal in the chat
/// shows its group at a glance, where anyone can propose a plan: that sends a
/// plan bubble people answer (Going / Can't make it) right in the chat.
@MainActor
@Observable
final class ChatModel {
    enum Screen: Equatable {
        case loading
        /// This chat has no group yet (on this device).
        case start
        case reviewInvite(String)
        case inviteDeliveryFailed(GroupSummary)
        /// Typing the new group's name.
        case naming
        case working(String, cancellation: PlanSummary? = nil)
        case glance(Availability)
        case pickingDate(Availability)
        /// Filling in a plan: its start and length (minutes).
        case proposing(Date, Int)
        case proposalDeliveryFailed(PlanSummary)
        /// A plan, opened from its bubble.
        case plan(PlanSummary)
        case unavailableDate
        /// Changing a plan's details.
        case editing(PlanSummary)
        case cancelled(PlanSummary, EditScope, CancellationReceipt, String?)
        case problem(String)
    }

    /// How much of the calendar the at-a-glance view shows.
    typealias Span = CalendarNavigation.Span

    let auth = AuthModel()
    private(set) var screen: Screen = .loading
    /// Everyone in the chat, including you.
    private(set) var participantCount = 1
    /// Your groups, offered on the start screen so a chat Coucal doesn't
    /// recognize can be linked instead of starting a duplicate.
    private(set) var groupLookupFailed = false
    private(set) var existingGroups: [GroupListItem] = []
    /// The calendar last shown, for "Sam is busy then" while proposing.
    private(set) var lastAvailability: Availability?
    /// Answering Going / Can't make it on the plan screen.
    private(set) var isAnswering = false

    /// Opens on the day; the Day | Week switch is under the calendar.
    private var navigation = CalendarNavigation()
    var span: Span { navigation.span }
    var range: DateInterval { navigation.range() }
    var canGoBack: Bool { range.start > Date.now }
    private(set) var isChangingRange = false

    /// Hooks to Messages, set by MessagesViewController.
    var currentStyle: @MainActor () -> MSMessagesAppPresentationStyle = { .compact }
    var requestStyle: @MainActor (MSMessagesAppPresentationStyle) -> Void = { _ in }
    var insertMessage: @MainActor (MSMessage) async throws -> Void = { _ in }
    /// Sends right away (no tap on send), for updating a plan bubble.
    var sendMessage: @MainActor (MSMessage) async throws -> Void = { _ in }
    /// Opens a link outside Messages (e.g. a location in Apple Maps).
    var openURL: @MainActor (URL) -> Void = { _ in }

    private let api = APIClient()
    private var conversationKey: String?
    // Invalidate in-flight calendar requests when navigating or starting cancellation.
    private var snapshot: WeekSnapshot?
    private var loadRevision = 0 {
        didSet {
            snapshot = nil
            isChangingRange = false
        }
    }
    /// Set when Coucal was opened by tapping an invite bubble.
    private var pendingInviteCode: String?
    /// Set when Coucal was opened by tapping a plan bubble.
    private var pendingPlanCode: String?
    /// Which date to open a repeating plan on (from its bubble or the calendar).
    private var pendingPlanDate: Date?
    /// The tapped plan bubble's session: sending a message in the same
    /// session replaces the bubble instead of adding a new one.
    private var planSession: MSSession?
    private var presentation = PlanPresentation()
    private var pendingUpdate: (message: MSMessage, error: String)?
    var updateError: String? { pendingUpdate?.error }
    var retryOpening: @MainActor () -> Void = {}
    var activeChatKey: @MainActor () -> String? = { nil }

    private func restoreCalendarStyle() {
        if let style = presentation.returnToCalendar(from: currentStyle()) { requestStyle(style) }
    }

    private func restoreDetailStyle() {
        if let style = presentation.returnToDetail(from: currentStyle()) { requestStyle(style) }
    }

    // MARK: Opening

    // Messages can reselect our own update bubble while sendMessage is
    // suspended, or after the receipt has appeared. Neither should open details.
    private func preservesCancellation(_ message: MSMessage?) -> Bool {
        let plan: PlanSummary
        let expiry: Date?
        switch screen {
        case .working(_, let current?):
            plan = current
            expiry = nil
        case .cancelled(let current, _, let receipt, _):
            plan = current
            expiry = receipt.expiresAt
        default:
            return false
        }
        return PlanPresentation.keepsCancellation(
            code: plan.shareCode, date: plan.originalStart, expiresAt: expiry,
            selectedURL: message?.url
        )
    }

    /// Coucal opened in a chat (possibly by tapping a bubble).
    func activate(in conversation: MSConversation) async {
        if case .reviewInvite = screen { screen = .loading }
        participantCount = conversation.remoteParticipantIdentifiers.count + 1
        let key = ConversationStore.key(for: conversation)
        loadRevision += 1
        if conversationKey != key {
            screen = .loading
            lastAvailability = nil
            presentation = PlanPresentation()
            pendingUpdate = nil
            planSession = nil
        }
        conversationKey = key
        pendingInviteCode = nil
        pendingPlanCode = nil
        let revision = loadRevision
        if preservesCancellation(conversation.selectedMessage), case .signedIn(let previous) = auth.state {
            await auth.restore()
            guard revision == loadRevision else { return }
            if case .signedIn(let current) = auth.state, current.user.id == previous.user.id { return }
            screen = .loading
            pendingUpdate = nil
            planSession = nil
        } else {
            if let message = conversation.selectedMessage { noteBubble(message) }
            // A linked chat always fetches fresh, authenticated availability.
            // Only skip /me when this process already verified this exact session.
            if conversation.selectedMessage == nil, case .signedIn(let me) = auth.state,
               let token = TokenStore.read(), auth.hasVerifiedSession(token),
               ConversationStore(userID: me.user.id).groupId(for: key) != nil {
                await load()
                return
            }
            await auth.restore()
            guard revision == loadRevision, !Task.isCancelled else { return }
        }
        await load()
    }

    /// A bubble was tapped while Coucal was already open.
    func selected(_ message: MSMessage) async {
        guard activeChatKey() == conversationKey, !preservesCancellation(message), noteBubble(message) else { return }
        await load()
    }

    /// Remembers what a tapped bubble is (an invite or a plan). Returns false
    /// if it's neither.
    @discardableResult
    private func noteBubble(_ message: MSMessage) -> Bool {
        guard let url = message.url else { return false }
        if let code = Self.inviteCode(in: url) {
            pendingPlanCode = nil
            pendingInviteCode = code
            return true
        }
        if let code = PlanPresentation.planCode(in: url) {
            pendingInviteCode = nil
            if case .glance = screen { presentation.calendar = currentStyle() }
            pendingUpdate = nil
            pendingPlanCode = code
            pendingPlanDate = PlanPresentation.planDate(in: url)
            planSession = message.session
            return true
        }
        return false
    }

    /// "Try again" after the server couldn't be reached.
    func activateAgain() async {
        await auth.restore()
        await load()
    }

    func signIn(using session: WebAuthenticationSession) async {
        await auth.signIn(using: session)
        await load()
    }

    /// Works out what to show: review a bubble, this chat's group, or the
    /// "start" screen.
    private var loadedUserID: String?

    func load() async {
        loadRevision += 1
        guard case .signedIn(let me) = auth.state else { return }
        if loadedUserID != me.user.id {
            loadedUserID = me.user.id
            lastAvailability = nil
            existingGroups = []
            screen = .loading
        }
        let links = ConversationStore(userID: me.user.id)
        guard let token = TokenStore.read(), auth.hasVerifiedSession(token) else {
            await auth.restore()
            return
        }
        let revision = loadRevision
        do {
            if let code = pendingPlanCode {
                pendingPlanCode = nil
                let date = pendingPlanDate
                pendingPlanDate = nil
                screen = .working("Opening plan…")
                let plan = try await api.plan(shareCode: code, at: date, token: token)
                guard revision == loadRevision else { return }
                // The plan's group is this chat's group, if they're in it.
                if plan.inGroup { remember(plan.groupId) }
                // The API falls back to another occurrence if the requested
                // date no longer exists. Never offer actions on that substitute.
                if let date, plan.repeats, date != plan.originalStart {
                    screen = .unavailableDate
                } else {
                    screen = .plan(plan)
                }
            } else if let code = pendingInviteCode {
                screen = .working("Checking invitation…")
                let memberships = try await api.myGroups(token: token)
                guard revision == loadRevision, pendingInviteCode == code else { return }
                pendingInviteCode = nil
                switch InviteDestination(code: code, memberships: memberships) {
                case .calendar(let groupId):
                    remember(groupId)
                    try await showGlance(groupId: groupId, token: token)
                case .review:
                    screen = .reviewInvite(code)
                }
            } else {
                if let key = conversationKey, let groupId = links.groupId(for: key) {
                    if case .glance = screen {} else { screen = .loading }
                    do {
                        try await showGlance(groupId: groupId, token: token)
                        return
                    } catch APIError.notFound {
                        // Only an implicit chat lookup can fall back silently.
                        guard revision == loadRevision else { return }
                        links.forget(key: key)
                        lastAvailability = nil
                    }
                }
                let groups: [GroupListItem]
                do {
                    groups = try await api.myGroups(token: token)
                } catch APIError.notSignedIn {
                    throw APIError.notSignedIn
                } catch {
                    guard revision == loadRevision else { return }
                    existingGroups = []
                    groupLookupFailed = true
                    screen = .start
                    return
                }
                guard revision == loadRevision else { return }
                groupLookupFailed = false
                if let key = conversationKey,
                   let id = links.migrateLink(for: key, memberOf: groups.map(\.id)) {
                    try await showGlance(groupId: id, token: token)
                    return
                }
                existingGroups = groups
                screen = .start
            }
        } catch APIError.notSignedIn {
            guard revision == loadRevision else { return }
            await auth.signOut()
        } catch APIError.notFound(let message) {
            guard revision == loadRevision else { return }
            // An unavailable bubble does not invalidate the chat link.
            pendingInviteCode = nil
            pendingPlanCode = nil
            screen = .problem(message)
        } catch {
            guard revision == loadRevision else { return }
            screen = .problem(error.localizedDescription)
        }
    }

    func confirmInvite(_ code: String) async {
        guard screen == .reviewInvite(code), let token = TokenStore.read() else { return }
        let key = conversationKey
        screen = .working("Joining…")
        do {
            let group = try await api.joinGroup(inviteCode: code, token: token)
            guard conversationKey == key else { return }
            remember(group.id)
            try await showGlance(groupId: group.id, token: token)
        } catch APIError.notSignedIn {
            await auth.signOut()
        } catch {
            screen = .problem(error.localizedDescription)
        }
    }

    /// "Already have a group for this chat?": link it instead of starting one.
    func link(to group: GroupListItem) async {
        guard let token = TokenStore.read() else { return }
        remember(group.id)
        screen = .loading
        do {
            try await showGlance(groupId: group.id, token: token)
        } catch {
            screen = .problem(error.localizedDescription)
        }
    }

    /// Clear local links only after the server confirms membership is gone.
    func leaveGroup(_ groupId: String) async {
        guard case .signedIn(let me) = auth.state,
              case .glance(let current) = screen, current.group.id == groupId,
              let token = TokenStore.read() else { return }
        let key = conversationKey
        loadRevision += 1
        screen = .working("Leaving group…")
        do {
            try await api.leaveGroup(groupId: groupId, token: token)
        } catch APIError.notSignedIn {
            await auth.signOut()
            return
        } catch {
            if conversationKey == key { screen = .problem(error.localizedDescription) }
            return
        }

        ConversationStore(userID: me.user.id).forget(groupId: groupId)
        existingGroups.removeAll { $0.id == groupId }
        if lastAvailability?.group.id == groupId { lastAvailability = nil }
        guard conversationKey == key else { return }
        screen = .loading
        loadRevision += 1
        pendingInviteCode = nil
        pendingPlanCode = nil
        pendingPlanDate = nil
        pendingUpdate = nil
        planSession = nil
        presentation = PlanPresentation()
        navigation = CalendarNavigation()
        isChangingRange = false
        await load()
    }

    // MARK: Starting a group

    /// Everyone in the chat is you and one other person.
    var isOneOnOne: Bool { participantCount == 2 }

    func beginStart() {
        guard case .start = screen else { return }
        // One-on-one chats don't need a name: it becomes "Rona & Sam" once
        // they join. Send the invite right away.
        if isOneOnOne {
            Task { await startGroup(named: nil) }
            return
        }
        screen = .naming
        // The keyboard only shows in the expanded (full-height) view.
        requestStyle(.expanded)
    }

    func cancelStart() {
        screen = .start
        requestStyle(.compact)
    }

    /// A nil name: named automatically (one-on-one chats).
    func startGroup(named name: String?) async {
        guard screen == (name == nil ? .start : .naming),
              let token = TokenStore.read(), let key = conversationKey, activeChatKey() == key else { return }
        let progress = Screen.working("Starting…")
        screen = progress
        do {
            let group = try await api.createGroup(name: name, token: token)
            guard conversationKey == key, activeChatKey() == key, screen == progress else { return }
            remember(group.id)
            await deliverInvite(group, key: key, token: token)
        } catch {
            guard conversationKey == key, screen == progress else { return }
            screen = .problem(error.localizedDescription)
        }
    }

    /// A resend or retry must reuse the existing group.
    func sendInvite(for group: GroupSummary) async {
        switch screen {
        case .glance(let current) where current.group.id == group.id: break
        case .inviteDeliveryFailed(let saved) where saved.id == group.id: break
        default: return
        }
        guard let key = conversationKey, activeChatKey() == key, let token = TokenStore.read() else { return }
        await deliverInvite(group, key: key, token: token)
    }

    private func deliverInvite(_ group: GroupSummary, key: String, token: String) async {
        let progress = Screen.working("Sending invite…")
        screen = progress
        let current = { self.conversationKey == key && self.activeChatKey() == key && self.screen == progress }
        let result = await BubbleDelivery.deliver(BubbleDelivery.inviteMessage(for: group), isCurrent: current,
                                                  send: sendMessage, insert: insertMessage)
        guard current() else { return }
        switch result {
        case .sent, .drafted:
            requestStyle(.compact)
            do {
                try await showGlance(groupId: group.id, token: token)
            } catch {
                guard current() else { return }
                screen = .problem(error.localizedDescription)
            }
        case .failed, .interrupted:
            screen = .inviteDeliveryFailed(group)
        }
    }

    // MARK: Proposing a plan

    /// From tapping the calendar (a time), holding and dragging (a time and
    /// length), or the "Propose a time" button (the next hour, 1 hour long).
    func beginProposal(at start: Date? = nil, minutes: Int? = nil) {
        let time = start ?? Calendar.current.nextDate(
            after: .now, matching: DateComponents(minute: 0), matchingPolicy: .nextTime
        )!
        presentation.calendar = currentStyle()
        screen = .proposing(time, minutes ?? 60)
        // The keyboard only shows in the expanded (full-height) view.
        requestStyle(.expanded)
    }

    func cancelProposal() {
        restoreCalendarStyle()
        if let availability = lastAvailability { screen = .glance(availability) } else { Task { await load() } }
    }

    func sendProposal(_ draft: PlanDraft) async {
        guard case .proposing = screen, let token = TokenStore.read(),
              let groupId = lastAvailability?.group.id, let key = conversationKey,
              activeChatKey() == key else { return }
        let progress = Screen.working("Creating plan…")
        screen = progress
        do {
            let plan = try await api.proposePlan(groupId: groupId, draft, token: token)
            guard conversationKey == key, screen == progress else { return }
            await deliverProposal(plan, key: key)
        } catch {
            guard conversationKey == key, screen == progress else { return }
            restoreCalendarStyle()
            screen = .problem(error.localizedDescription)
        }
    }

    func retryProposalDelivery() async {
        guard case .proposalDeliveryFailed(let plan) = screen, let key = conversationKey else { return }
        await deliverProposal(plan, key: key)
    }

    private func deliverProposal(_ plan: PlanSummary, key: String) async {
        let progress = Screen.working("Sending plan…")
        screen = progress
        let result = await BubbleDelivery.deliver(
            planMessage(for: plan, session: MSSession()),
            isCurrent: { self.conversationKey == key && self.activeChatKey() == key && self.screen == progress },
            send: sendMessage, insert: insertMessage
        )
        guard conversationKey == key, screen == progress else { return }
        switch result {
        case .sent, .drafted:
            if result == .drafted, let style = presentation.proposalInserted(from: currentStyle()) {
                requestStyle(style)
            }
            await backToCalendar()
        case .failed, .interrupted:
            screen = .proposalDeliveryFailed(plan)
        }
    }

    // MARK: Answering a plan

    /// RSVPs only update the server and the open plan. Everyone gets
    /// current attendance when they reopen the original bubble.
    /// For repeating plans `justThisDate` answers only the date on screen,
    /// otherwise every date ("all of them").
    func answer(_ response: PlanSummary.Response, justThisDate: Bool = false) async {
        guard case .plan(let current) = screen, let token = TokenStore.read() else { return }
        isAnswering = true
        defer { isAnswering = false }
        do {
            let updated = try await api.answer(
                shareCode: current.shareCode, response, occurrence: current.originalStart,
                justThisDate: justThisDate, token: token
            )
            guard screen == .plan(current) else { return }
            screen = .plan(updated)
        } catch {
            guard screen == .plan(current) else { return }
            screen = .problem(error.localizedDescription)
        }
    }

    // MARK: Editing a plan

    func beginEdit() {
        guard case .plan(let plan) = screen else { return }
        presentation.detail = currentStyle()
        screen = .editing(plan)
        // The keyboard only shows in the expanded (full-height) view.
        requestStyle(.expanded)
    }

    func cancelEdit() {
        guard case .editing(let plan) = screen else { return }
        screen = .plan(plan)
        restoreDetailStyle()
    }

    /// Saves the new details (everyone's Google Calendar is updated on the
    /// server) and sends one update in the originating conversation.
    func saveEdit(_ draft: PlanDraft, scope: EditScope = .all) async {
        guard case .editing(let plan) = screen, let token = TokenStore.read() else { return }
        guard let change = PlanChange(before: plan.editableDetails, after: draft, scope: scope) else {
            cancelEdit()
            return
        }
        let key = conversationKey
        let progress = Screen.working("Saving…")
        screen = progress
        do {
            let updated = try await api.editPlan(
                shareCode: plan.shareCode, draft, scope: scope, occurrence: plan.originalStart, token: token
            )
            guard key == conversationKey, screen == progress else { return }
            await notifyChat(about: updated, change: change)
            guard key == conversationKey, screen == progress else { return }
            screen = .plan(updated)
            restoreDetailStyle()
        } catch {
            guard key == conversationKey, screen == progress else { return }
            restoreDetailStyle()
            screen = .problem(error.localizedDescription)
        }
    }

    /// Send only after the server commits. A calendar tap has no session,
    /// so create one and reuse it for subsequent changes, including undo.
    private func notifyChat(about plan: PlanSummary, change: PlanChange) async {
        pendingUpdate = nil
        guard let key = conversationKey, activeChatKey() == key else { return }
        let session = planSession ?? MSSession()
        let message = change.message(title: plan.title, url: plan.url, session: session)
        let origin = screen
        do {
            try await sendMessage(message)
            guard conversationKey == key, screen == origin else { return }
            planSession = session
        } catch {
            guard conversationKey == key, screen == origin else { return }
            // A slow sync can outlast the recent touch required by Messages.
            // Avoid putting a stale cancellation in the composer before undo.
            pendingUpdate = (message, "Saved, but Messages couldn’t send the update.")
        }
    }

    func shareUpdate() async {
        guard let message = pendingUpdate?.message, let key = conversationKey, activeChatKey() == key else { return }
        let origin = screen
        pendingUpdate = nil
        do {
            try await insertMessage(message)
            guard conversationKey == key, screen == origin else { return }
            requestStyle(.compact)
        } catch {
            guard conversationKey == key, screen == origin else { return }
            pendingUpdate = (message, "Couldn’t add the update to Messages. Try again.")
        }
    }

    private func notifyCancellation(_ plan: PlanSummary, scope: EditScope, undone: Bool) async {
        let change = PlanChange(cancellationUndone: undone, scope: scope,
                                when: PlanTime.describe(plan.start, plan.end), repeats: plan.repeats)
        await notifyChat(about: plan, change: change)
    }

    // MARK: Cancellation

    func cancelPlan(scope: EditScope) async {
        guard case .plan(let plan) = screen, plan.inGroup, !plan.cancelled, !isAnswering,
              let token = TokenStore.read() else { return }
        let key = conversationKey
        loadRevision += 1
        let progress = Screen.working("Cancelling…", cancellation: plan)
        screen = progress
        do {
            let receipt = try await api.cancelPlan(plan, scope: scope, token: token)
            guard key == conversationKey, screen == progress else { return }
            await notifyCancellation(plan, scope: scope, undone: false)
            guard key == conversationKey, screen == progress else { return }
            screen = .cancelled(plan, scope, receipt, nil)
        } catch {
            guard key == conversationKey, screen == progress else { return }
            screen = .problem(error.localizedDescription)
        }
    }

    func undoCancellation() async {
        guard case .cancelled(let plan, let scope, let receipt, _) = screen,
              let token = TokenStore.read() else { return }
        let key = conversationKey
        loadRevision += 1
        let progress = Screen.working("Restoring…", cancellation: plan)
        screen = progress
        do {
            try await api.undoCancellation(receipt, token: token)
        } catch {
            guard key == conversationKey, screen == progress else { return }
            screen = .cancelled(plan, scope, receipt, error.localizedDescription)
            return
        }
        guard key == conversationKey, screen == progress else { return }
        await notifyCancellation(plan, scope: scope, undone: true)
        guard key == conversationKey, screen == progress else { return }
        // Reload the original occurrence, including its restored RSVPs.
        pendingPlanCode = plan.shareCode
        pendingPlanDate = plan.originalStart
        await load()
    }

    /// Tapping a plan on the calendar or in "Upcoming plans". There's no
    /// bubble to update, so answering there only changes the plan itself.
    func openPlan(shareCode: String, date: Date? = nil) async {
        presentation.calendar = currentStyle()
        pendingUpdate = nil
        pendingPlanCode = shareCode
        pendingPlanDate = date
        planSession = nil
        requestStyle(.expanded)
        await load()
    }

    /// Your own color for the plan on screen (nil = your group color). Personal,
    /// so the bubble in the chat doesn't change.
    func setPlanColor(_ color: String?) async {
        guard case .plan(let current) = screen, let token = TokenStore.read() else { return }
        do {
            let updated = try await api.setPlanColor(
                shareCode: current.shareCode, color: color, occurrence: current.originalStart, token: token
            )
            guard screen == .plan(current) else { return }
            screen = .plan(updated)
        } catch {
            guard screen == .plan(current) else { return }
            screen = .problem(error.localizedDescription)
        }
    }

    /// From a plan back to the chat's calendar.
    func backToCalendar() async {
        restoreCalendarStyle()
        pendingUpdate = nil
        planSession = nil
        await load()
    }

    // MARK: Helpers

    /// The bubble is static between edits, so keep live counts in the plan.
    private func planMessage(for plan: PlanSummary, session: MSSession) -> MSMessage {
        let layout = MSMessageTemplateLayout()
        let message = MSMessage(session: session)
        message.url = plan.url
        let when = PlanTime.bubble(plan.start, plan.end)
        layout.caption = plan.title
        layout.trailingCaption = "RSVP"
        layout.subcaption = plan.repeatLabel.map { "\(when) · \($0)" } ?? when
        message.summaryText = "\(plan.title) · \(when)"
        message.layout = layout
        return message
    }

    // MARK: Day / week

    func setSpan(_ newSpan: Span) async {
        guard newSpan != span else { return }
        var next = navigation
        next.span = newSpan
        await reloadRange(to: next)
    }

    /// ‹ and ›: one day or one week at a time, never before today.
    func move(by step: Int) async {
        guard step > 0 || canGoBack else { return }
        var next = navigation
        next.move(by: step)
        await reloadRange(to: next)
    }

    var selectedDay: Date { max(navigation.selectedDay ?? .now, .now) }

    func beginDatePicker() {
        guard case .glance(let availability) = screen, !isChangingRange else { return }
        presentation.calendar = currentStyle()
        screen = .pickingDate(availability)
        requestStyle(.expanded)
    }

    func finishDatePicker(_ date: Date?) async {
        guard case .pickingDate(let availability) = screen else { return }
        screen = .glance(availability)
        restoreCalendarStyle()
        if let date { await jump(to: date) }
    }

    func jump(to date: Date) async {
        guard !isChangingRange else { return }
        var next = navigation
        guard next.jump(to: date) else {
            navigation = next
            return
        }
        await reloadRange(to: next)
    }

    func refreshCalendar() async {
        guard !isChangingRange else { return }
        await reloadRange()
    }

    /// Loads the new day or week for the group on screen, keeping the current
    /// one visible meanwhile.
    private func reloadRange(to target: CalendarNavigation? = nil) async {
        guard !isChangingRange, case .glance(let current) = screen,
              let token = TokenStore.read(), auth.hasVerifiedSession(token) else { return }
        let revision = loadRevision
        isChangingRange = true
        defer { if revision == loadRevision { isChangingRange = false } }
        do {
            try await showGlance(groupId: current.group.id, token: token, refreshing: true, target: target)
        } catch APIError.notSignedIn {
            await auth.signOut()
        } catch {
            guard case .glance = screen else { return }
            screen = .problem(error.localizedDescription)
        }
    }

    private func showGlance(groupId: String, token: String, refreshing: Bool = false,
                            target: CalendarNavigation? = nil) async throws {
        guard case .signedIn(let me) = auth.state, auth.hasVerifiedSession(token) else { return }
        let desired = target ?? navigation
        let now = Date.now
        let requested = desired.range(now: now)
        let revision = loadRevision
        func stillCurrent() -> Bool {
            guard revision == loadRevision, !Task.isCancelled, auth.hasVerifiedSession(token),
                  TokenStore.read() == token else { return false }
            if !refreshing { return true }
            guard case .glance(let visible) = screen else { return false }
            return visible.group.id == groupId
        }
        let availability: Availability
        if target != nil, stillCurrent(),
           let cached = snapshot?.value(userID: me.user.id, groupID: groupId,
                                        range: requested, now: ProcessInfo.processInfo.systemUptime) {
            availability = cached
        } else {
            var week = desired
            week.span = .week
            let window = week.range(now: now)
            snapshot = nil
            do {
                let data = try await api.availability(groupId: groupId, from: window.start,
                                                      to: window.end, token: token)
                guard stillCurrent() else { return }
                let fresh = WeekSnapshot(userID: me.user.id, week: window, data: data,
                                         fetchedAt: ProcessInfo.processInfo.systemUptime)
                snapshot = fresh
                availability = fresh.clipped(to: requested)
            } catch {
                guard stillCurrent() else { return }
                throw error
            }
        }
        navigation = desired
        lastAvailability = availability
        screen = .glance(availability)
    }

    private func remember(_ groupId: String) {
        guard let key = conversationKey, case .signedIn(let me) = auth.state else { return }
        ConversationStore(userID: me.user.id).save(groupId: groupId, for: key)
    }

    /// The invite code in a join link: https://…/join/<code>.
    static func inviteCode(in url: URL) -> String? {
        let parts = url.pathComponents
        return parts.count == 3 && parts[1] == "join" ? parts[2] : nil
    }
}
