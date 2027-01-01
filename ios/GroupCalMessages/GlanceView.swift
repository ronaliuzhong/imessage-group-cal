import SwiftUI

/// A chat's group at a glance: the overlap calendar for a week or a day, then
/// who's free right now and who we're still waiting for.
struct GlanceView: View {
    @Environment(\.colorScheme) private var scheme
    let availability: Availability
    /// Everyone in the chat, including you (from Messages).
    let participantCount: Int
    let span: ChatModel.Span
    let range: DateInterval
    let canGoBack: Bool
    let isChangingRange: Bool
    let onSpan: (ChatModel.Span) -> Void
    let onMove: (Int) -> Void
    let onPickDate: () -> Void
    let onJump: (Date) -> Void
    let onInvite: () -> Void
    let onRefresh: () -> Void
    /// Propose a plan: at a tapped time or a held-and-dragged range (start and
    /// length in minutes), or (nil) the next hour.
    let onPropose: (Date?, Int?) -> Void
    /// Tapping a plan (on the calendar or in "Upcoming plans").
    let onOpenPlan: (_ shareCode: String, _ date: Date) -> Void
    let onLeave: () -> Void
    let onSignOut: () -> Void
    /// Returns an error message if deleting didn't work.
    let onDeleteAccount: () async -> String?

    var body: some View {
        GeometryReader { panel in
            ScrollView {
                GlanceContent(
                    availability: availability, participantCount: participantCount, span: span, range: range,
                    canGoBack: canGoBack, isChangingRange: isChangingRange,
                    // Fit the calendar to the panel (leaving room for the name,
                    // arrows and Day | Week switch), so the current hours show
                    // without expanding it.
                    calendarHeight: min(max(panel.size.height - 150, 160), 460),
                    onSpan: onSpan, onMove: onMove, onPickDate: onPickDate, onJump: onJump, onInvite: onInvite, onRefresh: onRefresh,
                    onPropose: onPropose, onOpenPlan: onOpenPlan,
                    onLeave: onLeave, onSignOut: onSignOut, onDeleteAccount: onDeleteAccount
                )
            }
            .background(Color(hex: scheme == .dark ? "#192129" : "#FAF8F4"))
        }
    }
}

/// GlanceView without the scrolling (so it can also be drawn to an image).
struct GlanceContent: View {
    let availability: Availability
    let participantCount: Int
    let span: ChatModel.Span
    let range: DateInterval
    let canGoBack: Bool
    let isChangingRange: Bool
    /// Height of the calendar's scrolling area.
    let calendarHeight: CGFloat
    let onSpan: (ChatModel.Span) -> Void
    let onMove: (Int) -> Void
    let onPickDate: () -> Void
    let onJump: (Date) -> Void
    let onInvite: () -> Void
    let onRefresh: () -> Void
    let onPropose: (Date?, Int?) -> Void
    let onOpenPlan: (_ shareCode: String, _ date: Date) -> Void
    let onLeave: () -> Void
    let onSignOut: () -> Void
    /// Returns an error message if deleting didn't work.
    let onDeleteAccount: () async -> String?

    @Environment(\.colorScheme) private var scheme
    private var ink: Color { scheme == .dark ? Color(hex: "#192129") : .white }

    @State private var confirmingLeave = false
    private var lastMember: Bool { availability.members.count == 1 }

    private var leaveExplanation: String {
        let consequence = lastMember
            ? "You’re the last member. Leaving permanently deletes this group and its plans."
            : "Rejoining won’t restore those RSVPs."
        return "You’ll stop sharing your availability with this group. Coucal will remove your upcoming RSVPs for this group and the matching events from your Google Calendar. \(consequence)"
    }

    @State private var confirmingDelete = false
    @State private var deleteError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(availability.group.name)
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Button { onPropose(nil, nil) } label: {
                    Label("Propose", systemImage: "plus")
                        .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.roundedRectangle(radius: 9))
                .foregroundStyle(ink)
                .fixedSize()
                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise")
                        .frame(width: 36, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Refresh calendar")
                .disabled(isChangingRange)
                Menu {
                    Button("Leave group…", role: .destructive) { confirmingLeave = true }
                    Divider()
                    Button("Sign out", action: onSignOut)
                    Button("Delete account…", role: .destructive) { confirmingDelete = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Group and account options")
            }
            .confirmationDialog("Leave “\(availability.group.name)”?", isPresented: $confirmingLeave, titleVisibility: .visible) {
                Button(lastMember ? "Leave and delete group" : "Leave group", role: .destructive, action: onLeave)
                Button("Stay in group", role: .cancel) {}
            } message: {
                Text(leaveExplanation)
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

            VStack(alignment: .leading, spacing: 6) {
                RangeNavigator(span: span, range: range, canGoBack: canGoBack, isLoading: isChangingRange,
                               onMove: onMove, onPickDate: onPickDate, onToday: { onJump(.now) }, onSpan: onSpan)
                    .disabled(isChangingRange)
                OverlapGrid(availability: availability, range: range, span: span, viewportHeight: calendarHeight,
                            onTapTime: { onPropose($0, nil) },
                            onPickRange: { start, end in onPropose(start, Int(end.timeIntervalSince(start) / 60)) },
                            onOpenPlan: onOpenPlan, onSwipe: { step in
                                guard !isChangingRange, step > 0 || canGoBack else { return }
                                onMove(step)
                            })
                    .allowsHitTesting(!isChangingRange)
                    .opacity(isChangingRange ? 0.5 : 1)
                Text("Tap a time or hold and drag to pick a range.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
            // "Right now" only makes sense when the day or week on screen
            // includes now.
            if range.contains(.now) {
                FreeNowSection(availability: availability)
            }
            if !availability.upcoming.isEmpty {
                UpcomingSection(plans: availability.upcoming, onOpenPlan: onOpenPlan)
            }
            WaitingSection(availability: availability, participantCount: participantCount, onInvite: onInvite)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .tint(Color(hex: scheme == .dark ? "#96B3C9" : "#773F25"))
    }
}

// MARK: - Free right now

private struct FreeNowSection: View {
    let availability: Availability

    private static let clock = Date.FormatStyle(date: .omitted, time: .shortened)

    private struct Row: Identifiable {
        let member: Availability.Member
        let status: MemberStatus
        var id: String { member.id }
        var isFree: Bool { if case .free = status { true } else { false } }
    }

    var body: some View {
        let now = Date.now
        let rows = availability.connectedMembers
            .compactMap { member in availability.status(of: member.id, at: now).map { Row(member: member, status: $0) } }
            // Free people first, then keep the group's order.
            .sorted { $0.isFree && !$1.isFree }

        VStack(alignment: .leading, spacing: 8) {
            Text("Right now").font(.headline)
            if rows.isEmpty {
                Text("Nobody's calendar is connected yet.")
                    .foregroundStyle(.secondary)
            } else if rows.count > 1, rows.allSatisfy(\.isFree) {
                Label("Everyone's free right now", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            ForEach(rows) { row in
                HStack {
                    Circle()
                        .fill(row.isFree ? Color.green : Color.secondary.opacity(0.4))
                        .frame(width: 8, height: 8)
                    Text(row.member.isYou ? "You" : row.member.name)
                    Spacer()
                    Text(describe(row.status))
                        .foregroundStyle(row.isFree ? Color.green : Color.secondary)
                }
                .font(.subheadline)
            }
        }
    }

    private func describe(_ status: MemberStatus) -> String {
        switch status {
        case .free(until: nil): "Free the rest of the day"
        case .free(until: let time?): "Free until \(time.formatted(Self.clock))"
        case .busy(until: let time): "Busy until \(time.formatted(Self.clock))"
        }
    }
}

// MARK: - Upcoming plans

private struct UpcomingSection: View {
    let plans: [Availability.Plan]
    let onOpenPlan: (_ shareCode: String, _ date: Date) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Upcoming plans").font(.headline)
            ForEach(plans) { plan in
                Button { onOpenPlan(plan.shareCode, plan.originalStart) } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Circle().fill(plan.color.calendarFill).frame(width: 10, height: 10).padding(.top, 5)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plan.title).foregroundStyle(.primary)
                            Text(PlanTime.describe(plan.start, plan.end))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            if let repeats = plan.repeatLabel {
                                Text(repeats).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Text(status(plan))
                            .font(.footnote)
                            .foregroundStyle(plan.myResponse == .going ? Color.green : Color.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func status(_ plan: Availability.Plan) -> String {
        switch plan.myResponse {
        case .going: "You're going"
        case .notGoing: "Can't make it"
        case nil: "\(plan.goingCount) going"
        }
    }
}

// MARK: - Waiting for...

private struct WaitingSection: View {
    let availability: Availability
    let participantCount: Int
    let onInvite: () -> Void

    var body: some View {
        let unconnected = availability.unconnectedMembers
        // Messages only tells us how many people are in the chat, not who,
        // so people who haven't joined can only be counted, not named.
        let notJoined = max(0, participantCount - availability.members.count)

        if !unconnected.isEmpty || notJoined > 0 {
            VStack(alignment: .leading, spacing: 8) {
                Text("Waiting for").font(.headline)
                ForEach(unconnected) { member in
                    Label {
                        Text("\(member.isYou ? "You" : member.name): calendar not connected")
                    } icon: {
                        Image(systemName: "calendar.badge.exclamationmark")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.orange)
                }
                if notJoined > 0 {
                    Label(
                        notJoined == 1 ? "1 person in this chat hasn't joined" : "\(notJoined) people in this chat haven't joined",
                        systemImage: "person.badge.plus"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    Button("Send the invite again", action: onInvite)
                        .font(.subheadline)
                }
            }
        }
    }
}

// MARK: - Day / week navigation

/// The Day | Week switch. Keeps its own selection so it responds instantly,
/// and follows `span` if it changes elsewhere.
private struct SpanPicker: View {
    let span: ChatModel.Span
    let onSpan: (ChatModel.Span) -> Void
    @State private var selection: ChatModel.Span

    init(span: ChatModel.Span, onSpan: @escaping (ChatModel.Span) -> Void) {
        self.span = span
        self.onSpan = onSpan
        _selection = State(initialValue: span)
    }

    var body: some View {
        Picker("View", selection: $selection) {
            ForEach(ChatModel.Span.allCases) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .onChange(of: selection) { _, new in if new != span { onSpan(new) } }
        .onChange(of: span) { _, new in selection = new }
    }
}

struct JumpToDateView: View {
    @State var draft: Date
    let onFinish: (Date?) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                HStack {
                    Button("Cancel") { onFinish(nil) }
                    Spacer()
                    Text("Jump to date").font(.headline)
                    Spacer()
                    Button("Go") { onFinish(draft) }
                        .buttonStyle(.borderedProminent)
                }
                DatePicker("Jump to date", selection: $draft,
                           in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
            }
            .padding()
        }
    }
}

private struct RangeNavigator: View {
    let span: ChatModel.Span
    let range: DateInterval
    let canGoBack: Bool
    let isLoading: Bool
    let onMove: (Int) -> Void
    let onPickDate: () -> Void
    let onToday: () -> Void
    let onSpan: (ChatModel.Span) -> Void

    var body: some View {
        VStack(spacing: 6) {
            navigation
            SpanPicker(span: span, onSpan: onSpan)
        }
    }

    private var navigation: some View {
        HStack(spacing: 6) {
            Button { onMove(-1) } label: { Image(systemName: "chevron.left") }
                .disabled(!canGoBack)
                .accessibilityLabel(span == .day ? "Previous day" : "Previous week")
            Button(action: onPickDate) {
                HStack(spacing: 5) {
                    Text(title).multilineTextAlignment(.center)
                    Image(systemName: "calendar")
                }
                .font(.subheadline.weight(.medium))
                .frame(minHeight: 36)
            }
            .accessibilityLabel("Jump to date, \(title)")
            .disabled(isLoading)
            Button { onMove(1) } label: { Image(systemName: "chevron.right") }
                .accessibilityLabel(span == .day ? "Next day" : "Next week")
            Spacer(minLength: 0)
            if isLoading { ProgressView().controlSize(.small) }
            if canGoBack {
                Button("Today", action: onToday)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 6)
                    .frame(minHeight: 36)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    private var title: String {
        let calendar = Calendar.current
        switch span {
        case .day:
            if !calendar.isDate(range.start, equalTo: .now, toGranularity: .year) {
                return range.start.formatted(.dateTime.month(.abbreviated).day().year())
            }
            return range.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        case .week:
            let last = calendar.date(byAdding: .day, value: -1, to: range.end)!
            let day = Date.FormatStyle().month(.abbreviated).day()
            let end = calendar.isDate(last, equalTo: .now, toGranularity: .year) ? day : day.year()
            return "\(range.start.formatted(day))–\(last.formatted(end))"
        }
    }
}

// MARK: - The overlap calendar

/// One or seven day columns. Busy time is drawn as gray blocks (darker = more
/// people busy), like events in Google Calendar, so the empty gaps are when
/// everyone's free. The week view uses short labels. The whole day scrolls
/// inside its own box, opening at the current hour.
private struct OverlapGrid: View {
    let availability: Availability
    let range: DateInterval
    let span: ChatModel.Span
    /// Height of the scrolling box.
    let viewportHeight: CGFloat
    /// Tapping the calendar proposes that time.
    let onTapTime: (Date) -> Void
    /// Holding and dragging proposes that range.
    let onPickRange: (Date, Date) -> Void
    /// Tapping a plan opens it.
    let onOpenPlan: (_ shareCode: String, _ date: Date) -> Void

    let onSwipe: (Int) -> Void

    /// A range being held-and-dragged on one day column.
    private struct DragPick: Equatable {
        let day: Int
        let range: ClosedRange<Int>
    }

    @State private var dragging: DragPick?
    @State private var holdStart: CGPoint?
    /// Width of the day columns, to tell which day a touch is on.
    @State private var columnsWidth: CGFloat = 0
    /// When a hold-and-drag last finished: lifting the finger after holding
    /// still can also count as a tap, which should be ignored.
    @State private var lastPickAt = Date.distantPast

    private let labelWidth: CGFloat = 43
    private static let hourLabel = Date.FormatStyle().hour(.defaultDigits(amPM: .abbreviated))

    private var compact: Bool { span == .week }
    private var hourHeight: CGFloat { compact ? 30 : 40 }

    private var days: [Date] {
        let calendar = Calendar.current
        var days: [Date] = []
        var day = range.start
        while day < range.end {
            days.append(day)
            day = calendar.date(byAdding: .day, value: 1, to: day)!
        }
        return days
    }

    @State private var position = ScrollPosition(edge: .top)
    @Environment(\.colorScheme) private var scheme

    private func openCalendar() {
        let now = Date.now
        let clock = Calendar.current.dateComponents([.hour, .minute], from: now)
        let hours = CGFloat(clock.hour ?? 0) + CGFloat(clock.minute ?? 0) / 60
        let offset = range.contains(now) ? hours * hourHeight - viewportHeight * 0.18 : 7 * hourHeight
        position.scrollTo(y: max(0, min(offset, 24 * hourHeight - viewportHeight)))
    }

    var body: some View {
        let total = availability.connectedMembers.count

        VStack(alignment: .leading, spacing: 6) {
            // Day names stay put while the hours scroll underneath.
            if days.count > 1 { dayHeader }
            if PersonLanes.applies(compact: compact, people: total) {
                HStack(spacing: 0) {
                    Color.clear.frame(width: labelWidth + 4, height: 1)
                    ForEach(Array(availability.connectedMembers.enumerated()), id: \.element.id) { index, person in
                        let parts = person.name.split(separator: " ")
                        let short = person.isYou ? "You" : String(parts.first ?? "")
                        let initials = person.isYou ? "You" : parts.prefix(2).compactMap { $0.first }.map(String.init).joined()
                        HStack(spacing: 3) {
                            Circle().fill(PersonLanes.color(at: index, scheme: scheme)).frame(width: 7, height: 7)
                            ViewThatFits(in: .horizontal) {
                                Text(short).fixedSize()
                                Text(initials).lineLimit(1)
                            }
                        }
                        .font(.caption.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(person.isYou ? "You" : person.name)
                    }
                }
            }
            Group {
                ScrollView {
                    HStack(alignment: .top, spacing: 4) {
                        VStack(alignment: .trailing, spacing: 0) {
                            ForEach(0..<24, id: \.self) { hour in
                                Text(Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: range.start)!.formatted(Self.hourLabel))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1).minimumScaleFactor(0.75)
                                    .frame(width: labelWidth, height: hourHeight, alignment: .topTrailing)

                            }
                        }
                        HStack(spacing: 2) {
                            ForEach(Array(days.enumerated()), id: \.element) { index, day in
                                DayColumn(availability: availability, day: day, firstHour: 0,
                                          hourHeight: hourHeight, total: total, compact: compact,
                                          dragRange: dragging?.day == index ? dragging?.range : nil,
                                          onOpenPlan: onOpenPlan)
                            }
                        }
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { columnsWidth = $0 }
                        .contentShape(Rectangle())
                        .onTapGesture(coordinateSpace: .local) { location in
                            guard Date.now.timeIntervalSince(lastPickAt) > 0.5,
                                  let (day, minute) = locate(location) else { return }
                            onTapTime(CalendarPick.tapTime(day: days[day], minute: minute))
                        }
                        .gesture(CalendarHold(action: handleHold))
                    }
                    .frame(height: 24 * hourHeight)
                }
                .frame(height: viewportHeight)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 20).onEnded { drag in
                        guard holdStart == nil, Date.now.timeIntervalSince(lastPickAt) > 0.5,
                              let step = CalendarNavigation.swipeStep(
                                horizontal: drag.translation.width, vertical: drag.translation.height
                              ) else { return }
                        onSwipe(step)
                    }
                )
                .sensoryFeedback(.selection, trigger: dragging != nil)
                .background(Color(hex: scheme == .dark ? "#202B34" : "#FFFCF7"))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary.opacity(0.2)))
                .scrollPosition($position)
                .onAppear { openCalendar() }
                .onChange(of: range) { openCalendar() }
            }
            if !PersonLanes.applies(compact: compact, people: total), total > 0 {
                HStack(spacing: 12) {
                    Swatch(color: .clear, label: availability.unconnectedMembers.isEmpty ? "Everyone free" : "No known conflicts")
                    if total > 1 {
                        Swatch(color: DayColumn.busyColor(busy: 1, of: 3, scheme: scheme), label: "Some busy")
                        Swatch(color: DayColumn.busyColor(busy: 1, of: 1, scheme: scheme), label: availability.unconnectedMembers.isEmpty ? "Everyone busy" : "All connected busy")
                    } else {
                        Swatch(color: DayColumn.busyColor(busy: 1, of: 1, scheme: scheme), label: "Busy")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    private func handleHold(_ state: UIGestureRecognizer.State, _ point: CGPoint) {
        switch state {
        case .began:
            holdStart = point
            dragging = pick(from: point, to: point)
        case .changed:
            if let holdStart { dragging = pick(from: holdStart, to: point) }
        default:
            defer {
                dragging = nil
                holdStart = nil
            }
            guard state == .ended, let holdStart,
                  let picked = pick(from: holdStart, to: point) else { return }
            lastPickAt = .now
            let (start, end) = CalendarPick.dates(day: days[picked.day], range: picked.range)
            onPickRange(start, end)
        }
    }

    /// Which day column a point is on, and how many minutes into that day.
    private func locate(_ point: CGPoint) -> (day: Int, minute: Double)? {
        let count = days.count
        guard count > 0, columnsWidth > 0 else { return nil }
        let columnWidth = (columnsWidth - 2 * CGFloat(count - 1)) / CGFloat(count)
        let day = min(max(Int(point.x / (columnWidth + 2)), 0), count - 1)
        let minute = min(max(Double(point.y / hourHeight) * 60, 0), Double(CalendarPick.dayMinutes))
        return (day, minute)
    }

    private func pick(from start: CGPoint, to current: CGPoint) -> DragPick? {
        guard let (day, downMinute) = locate(start) else { return nil }
        let currentMinute = min(max(Double(current.y / hourHeight) * 60, 0), Double(CalendarPick.dayMinutes))
        return DragPick(day: day, range: CalendarPick.dragRange(downMinute: downMinute, currentMinute: currentMinute))
    }

    private var dayHeader: some View {
        HStack(spacing: 2) {
            Color.clear.frame(width: labelWidth + 2, height: 1)
            ForEach(days, id: \.self) { day in
                let isToday = Calendar.current.isDateInToday(day)
                VStack(spacing: 2) {
                    Text(day.formatted(.dateTime.weekday(.narrow)))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(day.formatted(.dateTime.day()))
                        .font(.footnote.weight(isToday ? .semibold : .regular))
                        .foregroundStyle(isToday ? (scheme == .dark ? Color.black : Color.white) : Color.primary)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(isToday ? Color.accentColor : Color.clear))
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private extension Availability.Plan.Color {
    var calendarFill: Color { usesDefault == true ? Color(hex: "#41688C") : Color(hex: hex) }
    var calendarText: Color { usesDefault == true ? .white : Color(hex: text) }
}

private struct DayColumn: View {
    @Environment(\.colorScheme) private var scheme
    let availability: Availability
    let day: Date
    let firstHour: Int
    let hourHeight: CGFloat
    let total: Int
    let compact: Bool
    /// The range being held-and-dragged on this day, in minutes into the day.
    let dragRange: ClosedRange<Int>?
    let onOpenPlan: (_ shareCode: String, _ date: Date) -> Void

    var body: some View {
        let calendar = Calendar.current
        let top = calendar.date(bySettingHour: firstHour, minute: 0, second: 0, of: day)!
        let end = calendar.date(byAdding: .day, value: 1, to: day)!
        let now = Date.now

        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(Color.secondary.opacity(0.25))
            ForEach(firstHour..<24, id: \.self) { hour in
                Rectangle()
                    .fill(Color.secondary.opacity(0.12))
                    .frame(height: 1)
                    .offset(y: CGFloat(hour - firstHour) * hourHeight)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
            if PersonLanes.applies(compact: compact, people: total) {
                lanes(top: top, end: end)
            } else {
                ForEach(availability.segments.filter { $0.end > top && $0.start < end }, id: \.start) { segment in
                    block(for: segment, top: top, end: end)
                }
            }
            // Fade time that's already passed.
            if now > top {
                Rectangle()
                    .fill(Color(hex: scheme == .dark ? "#202B34" : "#FFFCF7").opacity(0.15))
                    .frame(height: y(min(now, end), from: top))
                    .frame(maxHeight: .infinity, alignment: .top)
            }
            ForEach(PlanCluster.layout(availability.plans, from: top, to: end,
                                       minimumDuration: 14 * 3600 / hourHeight)) { cluster in
                if cluster.width > 1 && (compact || cluster.width > 3) {
                    planList(cluster, top: top)
                } else {
                    GeometryReader { bounds in
                        let width = bounds.size.width / CGFloat(cluster.width)
                        ForEach(cluster.entries) { entry in
                            planBlock(entry.plan, top: top, end: end)
                                .frame(width: width)
                                .offset(x: CGFloat(entry.lane) * width)
                        }
                    }
                }
            }
            // Red "now" line.
            if now > top, now < end {
                Rectangle()
                    .fill(Color(hex: scheme == .dark ? "#FF858D" : "#A61920"))
                    .frame(height: 1.5)
                    .allowsHitTesting(false)
                    .offset(y: y(now, from: top))
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            if let dragRange { dragBox(dragRange) }
        }
        .clipped()
    }

    private func planList(_ cluster: PlanCluster, top: Date) -> some View {
        let count = cluster.entries.count
        return Menu {
            ForEach(cluster.entries) { entry in
                let plan = entry.plan
                Button {
                    onOpenPlan(plan.shareCode, plan.originalStart)
                } label: {
                    Text(plan.title)
                    Text(PlanTime.describe(plan.start, plan.end))
                }
            }
        } label: {
            ViewThatFits(in: .horizontal) {
                Text("\(count) plans").fixedSize()
                Label("\(count)", systemImage: "square.stack").fixedSize()
                Text("\(count)")
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(hex: "#41688C"), in: RoundedRectangle(cornerRadius: 4))
        }
        .accessibilityLabel("\(count) overlapping plans")
        .padding(.horizontal, 1)
        .frame(height: max(14, y(cluster.end, from: cluster.start)))
        .offset(y: y(cluster.start, from: top))
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// Solid if you’re going, a dashed
    /// outline if you haven't answered, faded and crossed out if you can't
    /// make it.
    @ViewBuilder
    private func planBlock(_ plan: Availability.Plan, top: Date, end: Date) -> some View {
        let blockTop = y(max(plan.start, top), from: top)
        let height = max(y(min(plan.end, end), from: top) - blockTop, 14)
        let color = plan.color.calendarFill
        let going = plan.myResponse == .going
        let declined = plan.myResponse == .notGoing
        let shape = RoundedRectangle(cornerRadius: 4)
        let clock = Date.FormatStyle(date: .omitted, time: .shortened)
        let times = "\(plan.start.formatted(clock))–\(plan.end.formatted(clock))"
        let outline = scheme == .dark && plan.color.usesDefault == true ? Color(hex: "#96B3C9") : color
        let attendance = "\(plan.goingCount) going"
        let title = Text(plan.title).fontWeight(.semibold).strikethrough(declined)
        let surface = Color(hex: scheme == .dark ? "#202B34" : "#FFFCF7")

        shape
            .fill(going ? color : surface.opacity(0.88))
            .overlay {
                if !going {
                    shape.fill(declined ? Color.secondary.opacity(0.12) : color.opacity(0.22))
                    shape.strokeBorder(declined ? Color.secondary : outline,
                                       style: StrokeStyle(lineWidth: 1.5, dash: declined ? [] : [4, 3]))
                }
            }
            .overlay {
                ViewThatFits {
                    if compact {
                        VStack(spacing: 0) {
                            title
                            Text(attendance)
                        }
                        .fixedSize()
                    } else {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack {
                                title
                                Spacer()
                                Text(attendance)
                            }
                            Text(times)
                        }
                        HStack {
                            title
                            Spacer()
                            Text(attendance)
                        }
                    }
                    title.minimumScaleFactor(0.85).frame(maxWidth: .infinity, alignment: .leading)
                }
                .lineLimit(1)
                .font(compact ? .caption2 : .caption)
                .foregroundStyle(going ? plan.color.calendarText : Color.primary)
                .padding(.horizontal, compact ? 2 : 6)
                .padding(.vertical, 1)
            }
            .clipped()
            .padding(.horizontal, compact ? 1 : 3)
            .frame(height: height)
            .contentShape(shape)
            .onTapGesture { onOpenPlan(plan.shareCode, plan.originalStart) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(plan.title), \(times), \(attendance)")
            .accessibilityValue(going ? "Going" : declined ? "Not going" : "Awaiting response")
            .accessibilityAddTraits(.isButton)
            .offset(y: blockTop)
            .frame(maxHeight: .infinity, alignment: .top)
    }

    /// The range being dragged: its times and how many are free for all of it.
    private func dragBox(_ range: ClosedRange<Int>) -> some View {
        let start = day.addingTimeInterval(Double(range.lowerBound) * 60)
        let end = day.addingTimeInterval(Double(range.upperBound) * 60)
        let clock = Date.FormatStyle(date: .omitted, time: .shortened)
        let busy = availability.busyMembers(from: start, to: end)?.count
        return RoundedRectangle(cornerRadius: compact ? 4 : 6)
            .fill(Color.accentColor.opacity(0.15))
            .strokeBorder(Color.accentColor, lineWidth: 2)
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(compact ? start.formatted(clock) : "\(start.formatted(clock))–\(end.formatted(clock))")
                        .fontWeight(.semibold)
                    if let busy, total > 0 {
                        Text("\(total - busy)/\(total) free")
                    }
                }
                .font(compact ? .caption2 : .caption)
                .foregroundStyle(Color.accentColor)
                .lineLimit(2)
                .padding(.horizontal, compact ? 2 : 6)
                .padding(.top, 2)
            }
            .frame(height: CGFloat(range.upperBound - range.lowerBound) / 60 * hourHeight)
            .offset(y: CGFloat(range.lowerBound) / 60 * hourHeight)
    }

    /// Day view: a thin column per person in their own color, showing when
    /// each one is busy. Gaps across every column are when everyone's free.
    private func lanes(top: Date, end: Date) -> some View {
        let people = availability.connectedMembers
        return GeometryReader { geo in
            let laneWidth = geo.size.width / CGFloat(people.count)
            ForEach(Array(people.enumerated()), id: \.element.id) { index, person in
                ForEach(availability.busyStretches(of: person.id, from: top, to: end), id: \.start) { stretch in
                    RoundedRectangle(cornerRadius: 4)
                        .fill(PersonLanes.color(at: index, scheme: scheme).opacity(0.78))
                        .frame(width: max(laneWidth - 3, 2), height: y(stretch.end, from: top) - y(stretch.start, from: top))
                        .offset(x: CGFloat(index) * laneWidth + 1.5, y: y(stretch.start, from: top))
                }
            }
        }
    }

    /// The strongest shade is reserved for all connected members being busy.
    static func busyColor(busy: Int, of total: Int, scheme: ColorScheme) -> Color {
        guard total > 0, busy > 0 else { return .clear }
        let dark = scheme == .dark
        let color = Color(hex: dark ? "#EBC190" : "#854626")
        if busy >= total { return color }
        let fraction = Double(busy - 1) / Double(max(1, total - 2))
        return color.opacity(dark ? 0.22 + 0.18 * fraction : 0.20 + 0.30 * fraction)
    }

    @ViewBuilder
    private func block(for segment: Availability.Segment, top: Date, end: Date) -> some View {
        let busy = segment.busyMemberIds.count
        let blockTop = y(max(segment.start, top), from: top)
        let height = y(min(segment.end, end), from: top) - blockTop
        if total > 0, busy > 0 {
            let everyone = busy >= total
            // Suppress only labels obscured by a plan, keeping the underlying shading.
            let obscured = availability.plans.contains { plan in
                plan.start < end && plan.end > max(segment.start, top)
                    && y(plan.start, from: top) < blockTop + (compact ? 15 : 34)
            }
            RoundedRectangle(cornerRadius: compact ? 4 : 6)
                .fill(Self.busyColor(busy: busy, of: total, scheme: scheme))
                .overlay(alignment: .topLeading) {
                    if !obscured, height >= (compact ? 15 : 16) {
                        Text(label(for: segment, everyone: everyone))
                            .font((compact ? Font.caption2 : Font.caption).weight(compact || everyone ? .semibold : .regular))
                            .foregroundStyle(everyone ? (scheme == .dark ? Color.black : Color.white) : Color.primary)
                            .lineLimit(compact ? 1 : 2)
                            .minimumScaleFactor(compact ? 0.75 : 1)
                            .padding(.horizontal, compact ? 2 : 6)
                            .padding(.top, compact ? 0 : 2)
                    }
                }
                .padding(.horizontal, 1)
                .frame(height: height)
                .offset(y: blockTop)
                .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    /// The day view has room to say who's busy ("Sam & Alex busy"); the
    /// narrow week columns show a count ("2 busy").
    private func label(for segment: Availability.Segment, everyone: Bool) -> String {
        if compact { return "\(segment.busyMemberIds.count) busy" }
        if everyone && availability.unconnectedMembers.isEmpty { return total == 1 ? "Busy" : "Everyone busy" }
        let busy = segment.busyMemberIds
        if busy.count > 2 { return "\(busy.count) busy" }
        let names = busy.map { id in
            let member = availability.members.first { $0.id == id }
            return member?.isYou == true ? "You" : (member?.name ?? "Someone")
        }
        return "\(names.joined(separator: " & ")) busy"
    }

    private func y(_ time: Date, from top: Date) -> CGFloat {
        CGFloat(time.timeIntervalSince(top) / 3600) * hourHeight
    }
}

private struct Swatch: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Color.secondary.opacity(0.4)))
                .frame(width: 10, height: 10)
            Text(label)
        }
    }
}

/// The day view's column-per-person layout: who gets which color, and when it
/// applies (2–6 people; the narrow week view and bigger groups use the gray
/// "how many are busy" blocks instead).
enum PersonLanes {
    static let maxPeople = 6

    private static let light = ["#527580", "#994925", "#C89340", "#9E3043", "#739B82", "#8874AB"]
    private static let dark = ["#7899A2", "#B97959", "#D6AD68", "#B96876", "#95BBA0", "#B3A1CF"]

    static func applies(compact: Bool, people: Int) -> Bool {
        !compact && (2...maxPeople).contains(people)
    }

    static func color(at index: Int, scheme: ColorScheme) -> Color {
        let colors = scheme == .dark ? dark : light
        return Color(hex: colors[index % colors.count])
    }
}


/// One recognizer tracks the entire hold. Moving before it begins lets the
/// scroll view win. Once recognized, the hold owns the drag until release.
private struct CalendarHold: UIGestureRecognizerRepresentable {
    let action: (UIGestureRecognizer.State, CGPoint) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let hold = UILongPressGestureRecognizer()
        hold.minimumPressDuration = 0.45
        hold.allowableMovement = 8
        return hold
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        action(recognizer.state, context.converter.location(in: .local))
    }
}
