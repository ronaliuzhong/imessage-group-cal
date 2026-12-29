import Foundation

struct CalendarNavigation {
    enum Span: String, CaseIterable, Identifiable {
        case day = "Day"
        case week = "Week"
        var id: Self { self }
    }

    // Ignore short drags and sideways drift while scrolling through hours.
    static func swipeStep(horizontal: CGFloat, vertical: CGFloat) -> Int? {
        guard abs(horizontal) >= 50, abs(horizontal) > 2 * abs(vertical) else { return nil }
        return horizontal < 0 ? 1 : -1
    }

    var span: Span = .day
    // nil follows today across midnight. A selected day survives span changes.
    var selectedDay: Date?

    func range(now: Date = .now, calendar: Calendar = .current) -> DateInterval {
        let day = calendar.startOfDay(for: max(selectedDay ?? now, now))
        let back = span == .week ? calendar.component(.weekday, from: day) - 1 : 0
        let start = calendar.date(byAdding: .day, value: -back, to: day)!
        let end = calendar.date(byAdding: .day, value: span == .week ? 7 : 1, to: start)!
        return DateInterval(start: start, end: end)
    }

    mutating func move(by step: Int, now: Date = .now, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        let day = calendar.startOfDay(for: max(selectedDay ?? today, today))
        let next = calendar.date(byAdding: .day, value: step * (span == .week ? 7 : 1), to: day)!
        selectedDay = next > today ? next : nil
    }
}
