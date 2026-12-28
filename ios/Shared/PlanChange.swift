import Foundation
import Messages

/// Compare the date the user edited with the submitted date. After an
/// all-series edit the API may return a different (next upcoming) date.
struct PlanChange: Equatable {
    enum Action: String {
        case updated = "Updated"
        case cancelled = "Cancelled"
        case restored = "Restored"
    }

    let action: Action
    let detail: String
    let scopeLabel: String?

    init?(before: PlanDraft, after: PlanDraft, scope: EditScope, calendar: Calendar = .current) {
        var changes: [String] = []
        let oldEnd = before.start.addingTimeInterval(Double(before.durationMinutes) * 60)
        let newEnd = after.start.addingTimeInterval(Double(after.durationMinutes) * 60)
        if before.start != after.start || oldEnd != newEnd {
            let old = PlanTime.describe(before.start, oldEnd, calendar: calendar)
            let new = PlanTime.describe(after.start, newEnd, calendar: calendar)
            if calendar.isDate(before.start, inSameDayAs: after.start),
               calendar.isDate(before.start, inSameDayAs: oldEnd),
               calendar.isDate(after.start, inSameDayAs: newEnd) {
                let time = Date.FormatStyle(date: .omitted, time: .shortened, calendar: calendar, timeZone: calendar.timeZone)
                changes.append("\(old) → \(after.start.formatted(time))–\(newEnd.formatted(time))")
            } else {
                changes.append("\(old) → \(new)")
            }
        }
        let location = after.location.trimmingCharacters(in: .whitespacesAndNewlines)
        if before.location != location {
            if location.isEmpty { changes.append("Location removed") }
            else if before.location.isEmpty { changes.append("Now at \(location)") }
            else { changes.append("\(before.location) → \(location)") }
        }
        if before.title != after.title { changes.append("Was “\(before.title)”") }
        if before.repeat != after.repeat { changes.append("Repeat schedule changed") }
        guard !changes.isEmpty else { return nil }
        action = .updated
        detail = changes.joined(separator: " · ")
        scopeLabel = Self.label(scope, repeats: before.repeat != nil)
    }

    init(cancellationUndone: Bool, scope: EditScope, when: String, repeats: Bool) {
        action = cancellationUndone ? .restored : .cancelled
        scopeLabel = Self.label(scope, repeats: repeats)
        detail = when
    }

    private static func label(_ scope: EditScope, repeats: Bool) -> String? {
        switch scope {
        case .this: "This date"
        case .following: "This and following"
        case .all: repeats ? "All dates" : nil
        }
    }

    @MainActor
    func message(title: String, url: URL, session: MSSession) -> MSMessage {
        let layout = MSMessageTemplateLayout()
        layout.caption = "\(action.rawValue): \(title)"
        layout.trailingCaption = scopeLabel
        layout.subcaption = detail
        let message = MSMessage(session: session)
        message.url = url
        message.layout = layout
        message.summaryText = [layout.caption, scopeLabel, detail].compactMap { $0 }.joined(separator: " · ")
        return message
    }
}

extension PlanSummary {
    var editableDetails: PlanDraft {
        PlanDraft(title: title, start: start, durationMinutes: Int(end.timeIntervalSince(start) / 60),
                  location: location ?? "", repeat: self.repeat)
    }
}
