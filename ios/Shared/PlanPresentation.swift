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
}
