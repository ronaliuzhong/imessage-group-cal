import Messages

/// Calendar → plan → edit can have two distinct return sizes. A proposal
/// only needs the calendar size. A direct bubble launch may have no prior
/// calendar, in which case Messages keeps its current presentation.
struct PlanPresentation {
    typealias Style = MSMessagesAppPresentationStyle
    var calendar: Style?
    var detail: Style?

    mutating func returnToCalendar(from current: Style) -> Style? {
        defer { self = PlanPresentation() }
        return calendar == current ? nil : calendar
    }

    /// Expose the draft bubble and Send button, even from a full-screen calendar.
    mutating func proposalInserted(from current: Style) -> Style? {
        self = PlanPresentation()
        return current == .compact ? nil : .compact
    }

    mutating func returnToDetail(from current: Style) -> Style? {
        defer { detail = nil }
        return detail == current ? nil : detail
    }

    /// Called only within the same chat. No selection means reactivation.
    static func keepsCancellation(code: String, date: Date, expiresAt: Date?,
                                  selectedURL: URL?, now: Date = .now) -> Bool {
        if let expiresAt, expiresAt <= now { return false }
        guard let selectedURL else { return true }
        guard planCode(in: selectedURL) == code else { return false }
        guard let selectedDate = planDate(in: selectedURL) else { return true }
        return selectedDate == date
    }

    /// The date in a plan link (repeating plans): …/p/<code>?at=<ISO date>.
    static func planDate(in url: URL) -> Date? {
        guard let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "at" })?.value
        else { return nil }
        // The server writes times like "2026-10-01T23:00:00.000Z".
        let withFraction = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        return (try? withFraction.parse(value)) ?? (try? Date.ISO8601FormatStyle().parse(value))
    }

    static func planCode(in url: URL) -> String? {
        let parts = url.pathComponents
        return parts.count == 3 && parts[1] == "p" ? parts[2] : nil
    }
}

/// Delivery starts only after the plan has been saved. A failed send can
/// outlast the recent tap required by Messages, so offer a composer fallback.
enum ProposalDelivery: Equatable {
    case sent, drafted, failed, interrupted

    @MainActor
    static func deliver(_ message: MSMessage, isCurrent: () -> Bool,
                        send: @MainActor (MSMessage) async throws -> Void,
                        insert: @MainActor (MSMessage) async throws -> Void) async -> Self {
        guard isCurrent() else { return .interrupted }
        do {
            try await send(message)
            return .sent
        } catch {
            guard isCurrent() else { return .interrupted }
            do {
                try await insert(message)
                return .drafted
            } catch {
                return .failed
            }
        }
    }
}

/// The editor shows two dates, while the API stores elapsed whole minutes.
struct PlanWindow {
    var start: Date
    var minutes: Int

    var allowedEnds: ClosedRange<Date> {
        start.addingTimeInterval(5 * 60)...start.addingTimeInterval(24 * 3600)
    }

    var end: Date {
        get { start.addingTimeInterval(Double(minutes) * 60) }
        set {
            let bounded = min(max(newValue, allowedEnds.lowerBound), allowedEnds.upperBound)
            minutes = Int((bounded.timeIntervalSince(start) / 60).rounded())
        }
    }
}
