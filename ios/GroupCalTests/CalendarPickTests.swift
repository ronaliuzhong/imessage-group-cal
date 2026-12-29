import Foundation
import Testing
@testable import GroupCal

struct CalendarPickTests {
    // Midnight of some day, and "now" as 1:00 AM that day, so the rest of the
    // day is in the future.
    let day = Date(timeIntervalSinceReferenceDate: 800_000_000 - 800_000_000.truncatingRemainder(dividingBy: 86_400))
    var earlyMorning: Date { day.addingTimeInterval(3600) }

    @Test func tapsSnapDownToTheHalfHour() {
        let t = CalendarPick.tapTime(day: day, minute: 19 * 60 + 25, now: earlyMorning)
        #expect(t == day.addingTimeInterval(19 * 3600))
        let u = CalendarPick.tapTime(day: day, minute: 19 * 60 + 31, now: earlyMorning)
        #expect(u == day.addingTimeInterval(19.5 * 3600))
    }

    @Test func tapsInThePastPickTheNextHalfHour() {
        let now = day.addingTimeInterval(15 * 3600 + 10 * 60) // 3:10 PM
        #expect(CalendarPick.tapTime(day: day, minute: 9 * 60, now: now) == day.addingTimeInterval(15.5 * 3600))
    }

    @Test func holdingDropsAnHourThenDraggingMovesTheEnd() {
        // Held at 7:05 PM without moving: 7:00–8:00.
        #expect(CalendarPick.dragRange(downMinute: 19 * 60 + 5, currentMinute: 19 * 60 + 5) == (19 * 60)...(20 * 60))
        // Dragged 50 minutes down: the end moves to 8:45 (rounded to 15 min).
        #expect(CalendarPick.dragRange(downMinute: 19 * 60 + 5, currentMinute: 19 * 60 + 55) == (19 * 60)...(20 * 60 + 45))
    }

    @Test func draggingUpNeverGoesBelowFifteenMinutes() {
        #expect(CalendarPick.dragRange(downMinute: 600, currentMinute: 400) == 600...615)
    }

    @Test func dragsStayWithinTheDay() {
        let late = CalendarPick.dragRange(downMinute: 23 * 60 + 50, currentMinute: 24 * 60)
        #expect(late.lowerBound == 23 * 60 + 45)
        #expect(late.upperBound == 24 * 60)
    }

    @Test func draggedRangesInThePastMoveForwardKeepingTheirLength() {
        let now = day.addingTimeInterval(15 * 3600 + 5 * 60) // 3:05 PM
        let (start, end) = CalendarPick.dates(day: day, range: (14 * 60)...(15 * 60 + 30), now: now)
        #expect(start == day.addingTimeInterval(15.25 * 3600))
        #expect(end.timeIntervalSince(start) == 90 * 60)
    }
}

struct CalendarNavigationTests {
    @Test func jumpingAcrossYearsPreservesTheDayWithinAWeek() {
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 12))!
        let leapDay = calendar.date(from: DateComponents(year: 2028, month: 2, day: 29))!
        var nav = CalendarNavigation()
        nav.span = .week
        let changed = nav.jump(to: leapDay, now: now, calendar: calendar)
        #expect(changed)
        #expect(nav.range(now: now, calendar: calendar).contains(leapDay))
        let nextDay = calendar.date(byAdding: .day, value: 1, to: leapDay)!
        let reload = nav.jump(to: nextDay, now: now, calendar: calendar)
        #expect(!reload)
        nav.span = .day
        #expect(nav.range(now: now, calendar: calendar).start == nextDay)
        let returned = nav.jump(to: .distantPast, now: now, calendar: calendar)
        #expect(returned)
        #expect(nav.selectedDay == nil)
        #expect(nav.range(now: now, calendar: calendar).start == calendar.startOfDay(for: now))
    }

    @Test func swipesIgnoreShortDragsAndScrolling() {
        #expect(CalendarNavigation.swipeStep(horizontal: -90, vertical: 10) == 1)
        #expect(CalendarNavigation.swipeStep(horizontal: 80, vertical: -15) == -1)
        #expect(CalendarNavigation.swipeStep(horizontal: 30, vertical: 0) == nil)
        #expect(CalendarNavigation.swipeStep(horizontal: -80, vertical: 55) == nil)
        #expect(CalendarNavigation.swipeStep(horizontal: 60, vertical: -200) == nil)
    }

    @Test func weekPagingPreservesWeekdayAcrossDaylightSaving() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 3, day: 4, hour: 12))!
        var navigation = CalendarNavigation()
        navigation.move(by: 9, now: now, calendar: calendar)
        let selected = navigation.range(now: now, calendar: calendar)
        navigation.span = .week
        let week = navigation.range(now: now, calendar: calendar)
        #expect(week.contains(selected.start))
        #expect(calendar.component(.weekday, from: week.start) == 1)
        #expect(week.duration == 167 * 3600)
        navigation.span = .day
        #expect(navigation.range(now: now, calendar: calendar) == selected)
        navigation.span = .week
        navigation.move(by: -1, now: now, calendar: calendar)
        navigation.span = .day
        #expect(calendar.component(.day, from: navigation.range(now: now, calendar: calendar).start) == 6)
        navigation.move(by: -7, now: now, calendar: calendar)
        #expect(navigation.range(now: now, calendar: calendar).start == calendar.startOfDay(for: now))
    }
}
