import Foundation
import Messages
import Testing
@testable import GroupCal

struct PlanManagementTests {
    @Test(arguments: [PlanPresentation.Style.compact, .expanded])
    func cancelledProposalRestoresCalendar(_ style: PlanPresentation.Style) {
        var presentation = PlanPresentation(calendar: style)
        let requested = presentation.returnToCalendar(from: .expanded)
        #expect((requested ?? .expanded) == style)
        #expect(presentation.returnToCalendar(from: .compact) == nil)
    }

    @Test(arguments: [PlanPresentation.Style.compact, .expanded])
    func insertedProposalExposesSendButton(_ style: PlanPresentation.Style) {
        var presentation = PlanPresentation(calendar: style)
        #expect(presentation.proposalInserted(from: .expanded) == .compact)
        #expect(presentation.returnToCalendar(from: .compact) == nil)
        #expect(presentation.proposalInserted(from: .compact) == nil)
    }

    @Test(arguments: [PlanPresentation.Style.compact, .expanded], [PlanPresentation.Style.compact, .expanded])
    func editorAndPlanReturnIndependently(calendar: PlanPresentation.Style, detail: PlanPresentation.Style) {
        var presentation = PlanPresentation(calendar: calendar, detail: detail)
        let editRequest = presentation.returnToDetail(from: .expanded)
        #expect((editRequest ?? .expanded) == detail)
        let planRequest = presentation.returnToCalendar(from: detail)
        #expect((planRequest ?? detail) == calendar)
        #expect((planRequest == nil) == (calendar == detail))
    }

    @Test func directBubbleDoesNotForceCompact() {
        var presentation = PlanPresentation()
        #expect(presentation.returnToCalendar(from: .expanded) == nil)
    }

    let before = PlanDraft(title: "Dinner", start: Date(timeIntervalSince1970: 1_900_000_000),
                           durationMinutes: 60, location: "Cafe", repeat: nil)

    @Test func unchangedDetailsDoNotNotify() {
        var draft = before
        draft.location += " "
        #expect(PlanChange(before: before, after: draft, scope: .all) == nil)
    }

    @Test func timeAndPlaceAreCombined() throws {
        var draft = before
        draft.start.addTimeInterval(3600)
        draft.location = "Park"
        let change = try #require(PlanChange(before: before, after: draft, scope: .this))
        #expect(change.detail.contains("Cafe → Park"))
        #expect(change.detail.contains(before.start.formatted(date: .omitted, time: .shortened)))
        #expect(change.detail.contains(draft.start.formatted(date: .omitted, time: .shortened)))
        #expect(change.scopeLabel == "This date")
    }

    @Test func locationRemovalAndFollowingScope() throws {
        var draft = before
        draft.location = ""
        let change = try #require(PlanChange(before: before, after: draft, scope: .following))
        #expect(change.detail == "Location removed")
        #expect(change.scopeLabel == "This and following")
    }

    @MainActor @Test func calendarEditProducesOneUpdateBubble() throws {
        var draft = before
        draft.location = "Park"
        let change = try #require(PlanChange(before: before, after: draft, scope: .all))
        let url = URL(string: "https://example.com/p/test")!
        let message = change.message(title: draft.title, url: url, session: MSSession())
        #expect(message.url == url)
        #expect(message.summaryText == "Updated: Dinner · Cafe → Park")
        #expect((message.layout as? MSMessageTemplateLayout)?.subcaption == "Cafe → Park")
    }

    @MainActor @Test(arguments: [EditScope.this, .following, .all])
    func cancellationAndUndoIdentifyAffectedDates(_ scope: EditScope) {
        let session = MSSession()
        let url = URL(string: "https://example.com/p/test")!
        let label = scope == .this ? "This date" : scope == .following ? "This and following" : "All dates"
        for undone in [false, true] {
            let change = PlanChange(cancellationUndone: undone, scope: scope, when: "Friday", repeats: true)
            let message = change.message(title: "Dinner", url: url, session: session)
            let action = undone ? "Restored" : "Cancelled"
            #expect(message.summaryText == "\(action): Dinner · \(label) · Friday")
            #expect((message.layout as? MSMessageTemplateLayout)?.caption == "\(action): Dinner")
        }
    }

    @Test func reopeningBubbleFetchesCurrentAttendanceForOriginalDate() {
        let client = APIClient(baseURL: URL(string: "https://example.com")!)
        let request = client.planRequest(shareCode: "dinner", at: before.start, token: "test")
        #expect(request.cachePolicy == .reloadIgnoringLocalCacheData)
        #expect(request.url?.path == "/api/app/plans/dinner")
        let iso = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        #expect(request.url?.query(percentEncoded: false) == "at=" + before.start.formatted(iso))
    }

    @Test func cancellationSurvivesReselectionDuringSendAndUntilExpiry() {
        let date = Date(timeIntervalSince1970: 0)
        func keeps(_ link: String?, _ expiry: Date?) -> Bool {
            PlanPresentation.keepsCancellation(
                code: "dinner", date: date, expiresAt: expiry,
                selectedURL: link.flatMap { URL(string: $0) }, now: date
            )
        }
        let same = "https://example.com/p/dinner?at=1970-01-01T00:00:00.000Z"
        for expiry in [nil, date.addingTimeInterval(120)] {
            #expect(keeps(nil, expiry))
            #expect(keeps(same, expiry))
            #expect(keeps("https://example.com/p/dinner", expiry))
            #expect(!keeps("https://example.com/p/lunch", expiry))
            #expect(!keeps("https://example.com/join/test", expiry))
            #expect(!keeps("https://example.com/p/dinner?at=1970-01-02T00:00:00Z", expiry))
        }
        #expect(!keeps(same, date))
        #expect(!keeps(nil, date))
    }

    @MainActor @Test(arguments: [BubbleDelivery.sent, .drafted, .failed, .interrupted])
    func sendsOnceAndOnlyDraftsInOriginalChat(_ expected: BubbleDelivery) async {
        let message = MSMessage(session: MSSession())
        var current = true
        var sends = 0
        var drafts = 0
        let result = await BubbleDelivery.deliver(message, isCurrent: { current }, send: { bubble in
            #expect(bubble === message)
            sends += 1
            if expected == .interrupted { current = false }
            if expected != .sent { throw CancellationError() }
        }, insert: { bubble in
            #expect(bubble === message)
            drafts += 1
            if expected == .failed { throw CancellationError() }
        })
        #expect(result == expected)
        #expect(sends == 1)
        #expect(drafts == ((expected == .drafted || expected == .failed) ? 1 : 0))
    }
}

extension PlanManagementTests {
    @MainActor @Test(arguments: [true, false])
    func groupInviteUsesSavedLinkAndCaption(autoNamed: Bool) async {
        let group = GroupSummary(id: "g", name: "Dinner", autoNamed: autoNamed,
                                 inviteCode: "abc", joinUrl: URL(string: "https://example.com/join/abc")!)
        let message = BubbleDelivery.inviteMessage(for: group)
        #expect(message.url == group.joinUrl)
        #expect(message.summaryText == (autoNamed ? "See when we're both free" : "Join Dinner on Coucal"))
        let result = await BubbleDelivery.deliver(message, isCurrent: { false }, send: { _ in
            Issue.record("Sent to a different conversation")
        }, insert: { _ in
            Issue.record("Drafted in a different conversation")
        })
        #expect(result == .interrupted)
    }
}
