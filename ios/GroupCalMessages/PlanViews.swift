import SwiftUI

/// Filling in a plan: proposing a new one (the time comes from where the
/// calendar was tapped) or editing one. It warns if anyone's busy then, like
/// the website.
struct ProposeForm: View {
    /// Editing a repeating plan: saving asks which dates the change is for.
    struct RepeatingEdit {
        /// The plan's own first date ("this and following" = all).
        let isFirstDate: Bool
    }

    let heading: String
    let submitLabel: String
    let footnote: String?
    let initialRepeat: RepeatRule?
    let repeatingEdit: RepeatingEdit?
    /// The calendar on screen, for the "busy then" warning.
    let availability: Availability?
    let originalPlan: PlanSummary?
    let onSend: (PlanDraft, EditScope) -> Void
    let onCancel: () -> Void

    @State private var title: String
    @State private var window: PlanWindow
    private var start: Date { window.start }
    @State private var location: String
    @State private var preset: RepeatPreset
    /// The "Custom…" settings (kept while switching presets back and forth).
    @State private var custom: RepeatRule
    @State private var askingScope = false
    @State private var places = LocationSearch()
    /// The suggestion just picked, so picking it doesn't search again.
    @State private var pickedLocation: String?
    @FocusState private var titleFocused: Bool

    init(
        heading: String = "New plan",
        submitLabel: String = "Create & Send",
        footnote: String? = "Sending marks you as going and requests a Google Calendar sync.",
        initialTitle: String = "",
        initialLocation: String = "",
        initialStart: Date,
        initialMinutes: Int = 60,
        initialRepeat: RepeatRule? = nil,
        repeatingEdit: RepeatingEdit? = nil,
        availability: Availability?,
        originalPlan: PlanSummary? = nil,
        onSend: @escaping (PlanDraft, EditScope) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.heading = heading
        self.submitLabel = submitLabel
        self.footnote = footnote
        self.initialRepeat = initialRepeat
        self.repeatingEdit = repeatingEdit
        self.availability = availability
        self.originalPlan = originalPlan
        self.onSend = onSend
        self.onCancel = onCancel
        _title = State(initialValue: initialTitle)
        _location = State(initialValue: initialLocation)
        _window = State(initialValue: PlanWindow(start: initialStart, minutes: initialMinutes))
        let preset = RepeatPreset(initialRepeat, start: initialStart)
        _preset = State(initialValue: preset)
        _custom = State(initialValue: initialRepeat ?? RepeatPreset.custom.rule(for: initialStart)!)
    }

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var currentRepeat: RepeatRule? {
        preset.resolved(for: start, custom: custom)
    }

    private var draft: PlanDraft {
        PlanDraft(title: trimmedTitle, start: start, durationMinutes: window.minutes, location: location, repeat: currentRepeat)
    }

    /// "This event" can't change how a plan repeats, like the website.
    private var repeatChanged: Bool { currentRepeat != initialRepeat }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Cancel", action: onCancel)
                Spacer()
                Text(heading).font(.headline)
                Spacer()
                Button(submitLabel) {
                    if repeatingEdit != nil { askingScope = true } else { onSend(draft, .all) }
                }
                .fontWeight(.semibold)
                .disabled(trimmedTitle.isEmpty || !window.allowedEnds.contains(window.end))
            }
            .padding(.horizontal)
            .frame(minHeight: 48)
            ScrollView {
                fields.padding(.horizontal).padding(.bottom)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .modifier(ExtensionAppearance())
        .onAppear { if trimmedTitle.isEmpty { titleFocused = true } }
        // Like Google Calendar: which dates does this change apply to?
        .confirmationDialog("Save changes for…", isPresented: $askingScope, titleVisibility: .visible) {
            if !repeatChanged {
                Button("This event") { onSend(draft, .this) }
            }
            if repeatingEdit?.isFirstDate == false {
                Button("This and following events") { onSend(draft, .following) }
            }
            Button("All events") { onSend(draft, .all) }
        } message: {
            if repeatChanged {
                Text("Changing how it repeats applies to more than one date.")
            }
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("What’s the plan?", text: $title)
                .textFieldStyle(.roundedBorder)
                .focused($titleFocused)
                .submitLabel(.done)
            locationField
            DatePicker("Starts", selection: $window.start, in: Date.now...)
            Divider()
            DatePicker("Ends", selection: $window.end, in: window.allowedEnds)
            Divider()
            LabeledContent("Repeat") {
                Picker("Repeat", selection: $preset) {
                    ForEach(RepeatPreset.allCases) { Text($0.label(for: start)).tag($0) }
                }
                .labelsHidden()
            }
            if preset == .custom {
                CustomRepeatEditor(rule: $custom, start: start)
            }
            if let currentRepeat {
                RepeatEndEditor(rule: $custom, start: start)
                Text(currentRepeat.summary(start: start)).font(.footnote).foregroundStyle(.secondary)
            }
            Divider()
            busyWarning
            if let footnote {
                Text(footnote).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private var locationField: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Location (optional)", text: $location)
                .textFieldStyle(.roundedBorder)
                .onChange(of: location) {
                    if location != pickedLocation { places.update(location) }
                }
            ForEach(places.suggestions) { place in
                Button {
                    pickedLocation = place.text
                    location = place.text
                    places.clear()
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "mappin.circle.fill").foregroundStyle(.red)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(place.title).foregroundStyle(.primary)
                            if !place.subtitle.isEmpty {
                                Text(place.subtitle).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
        }
    }

    @State private var editResult: APIClient.EditCheck?

    @ViewBuilder private var busyWarning: some View {
        let firstOnly = currentRepeat != nil ? " (first occurrence only)" : ""
        if let plan = originalPlan {
            if start != plan.start || window.end != plan.end {
                let interval = DateInterval(start: start, end: window.end)
                VStack(alignment: .leading, spacing: 4) {
                    if let result = editResult {
                        if !result.busyNames.isEmpty {
                            Label("Busy during some or all of this\(firstOnly): " + result.busyNames.joined(separator: ", "),
                                  systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        } else if !result.incomplete {
                            Label("Everyone’s free then" + firstOnly, systemImage: "checkmark.circle").foregroundStyle(.tint)
                        }
                        if result.incomplete {
                            Text("Couldn’t check all calendars.").foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Checking availability…").foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline)
                .task(id: interval) {
                    editResult = nil
                    do {
                        try await Task.sleep(for: .milliseconds(350))
                        guard let token = TokenStore.read() else { throw APIError.notSignedIn }
                        let result = try await APIClient().checkEdit(plan, start: interval.start, end: interval.end, token: token)
                        if !Task.isCancelled { editResult = result }
                    } catch {
                        if !Task.isCancelled { editResult = .init(busyNames: [], incomplete: true) }
                    }
                }
            }
        } else if let availability, let busy = availability.busyMembers(from: start, to: window.end) {
            if availability.connectedMembers.isEmpty {
                EmptyView()
            } else if busy.isEmpty {
                let status = availability.unconnectedMembers.isEmpty ? "Everyone’s free then" : "No conflicts on connected calendars"
                Label(status + firstOnly, systemImage: "checkmark.circle")
                    .font(.subheadline)
                    .foregroundStyle(.tint)
            } else {
                Label(
                    "Busy during some or all of this\(firstOnly): \(busy.map { $0.isYou ? "You" : $0.name }.joined(separator: ", "))",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.subheadline)
                .foregroundStyle(.orange)
            }
        }
    }

}

/// Custom intervals and weekdays. All presets share RepeatEndEditor.
private struct CustomRepeatEditor: View {
    @Binding var rule: RepeatRule
    let start: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Unit", selection: $rule.freq) {
                Text("Days").tag(RepeatRule.Frequency.daily)
                Text("Weeks").tag(RepeatRule.Frequency.weekly)
                Text("Months").tag(RepeatRule.Frequency.monthly)
            }
            .pickerStyle(.segmented)
            Stepper(value: $rule.interval, in: 1...RepeatRule.maxInterval) {
                Text("Every \(rule.interval) \(unitName)")
            }
            if rule.freq == .weekly {
                weekdayPicker
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(uiColor: .secondarySystemBackground)))
        .onChange(of: rule.freq) {
            // Weekdays only mean something for weekly repeats.
            if rule.freq == .weekly, rule.weekdays.isEmpty {
                rule.weekdays = [Calendar.current.component(.weekday, from: start) - 1]
            }
        }
    }

    private var unitName: String {
        let unit = [RepeatRule.Frequency.daily: "day", .weekly: "week", .monthly: "month"][rule.freq]!
        return rule.interval == 1 ? unit : "\(unit)s"
    }

    private var weekdayPicker: some View {
        let symbols = Calendar.current.veryShortWeekdaySymbols
        return HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { day in
                let on = rule.weekdays.contains(day)
                Button {
                    if on {
                        // Keep at least one day picked.
                        if rule.weekdays.count > 1 { rule.weekdays.removeAll { $0 == day } }
                    } else {
                        rule.weekdays = (rule.weekdays + [day]).sorted()
                    }
                } label: {
                    Text(symbols[day])
                        .font(.footnote.weight(.semibold))
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(on ? Color.accentColor : Color(uiColor: .tertiarySystemFill)))
                        .foregroundStyle(on ? Color.white : Color.primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.weekdaySymbols[day])
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

}

private struct RepeatEndEditor: View {
    @Binding var rule: RepeatRule
    let start: Date

    var body: some View {
        Divider()
        LabeledContent("End repeat") {
            Picker("End repeat", selection: $rule.ends) {
                Text("Never").tag(RepeatRule.Ends.never)
                Text("On a date").tag(RepeatRule.Ends.on)
                Text("After").tag(RepeatRule.Ends.after)
            }
            .labelsHidden()
        }
        .onChange(of: rule.ends, initial: true) { normalizeDate() }
        .onChange(of: start) { normalizeDate() }
        switch rule.ends {
        case .never:
            EmptyView()
        case .on:
            DatePicker("Last date", selection: untilBinding, in: Calendar.current.startOfDay(for: start)..., displayedComponents: .date)
        case .after:
            Stepper(value: $rule.count, in: 1...RepeatRule.maxCount) {
                Text(rule.count == 1 ? "1 time" : "\(rule.count) times")
            }
        }
    }

    private func normalizeDate() {
        guard rule.ends == .on else { return }
        rule.untilDate = Self.string(from: max(start, untilBinding.wrappedValue))
    }

    /// "Ends on" as a date picker, stored as "YYYY-MM-DD" like the server.
    private var untilBinding: Binding<Date> {
        Binding(
            get: { Self.date(from: rule.untilDate) ?? Calendar.current.date(byAdding: .month, value: 1, to: start)! },
            set: { rule.untilDate = Self.string(from: $0) }
        )
    }

    private static func string(from date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    private static func date(from string: String) -> Date? {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

/// A plan, opened by tapping its bubble or tapping it on the calendar: when,
/// where, who's going, and Going / Can't make it. For repeating plans it's
/// one date, and answering asks "just this date or all of them".
struct PlanView: View {
    let plan: PlanSummary
    let isAnswering: Bool
    let onAnswer: (_ response: PlanSummary.Response, _ justThisDate: Bool) -> Void
    let onBack: () -> Void
    let onEdit: () -> Void
    let onCancelPlan: (EditScope) -> Void
    /// Opens a link (Apple Maps for the location) from inside Messages.
    let onOpenURL: (URL) -> Void
    /// Your color for the plan (nil = back to your group color).
    let onSetColor: (String?) -> Void

    @Environment(\.colorScheme) private var scheme
    /// Waiting for "just this date or all of them".
    @State private var pendingAnswer: PlanSummary.Response?

    /// Any group member can edit, like on the website.
    private var canEdit: Bool { plan.inGroup && !plan.cancelled }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    // Back to the chat's calendar, top left like other iPhone apps.
                    Button(action: onBack) {
                        Label("Calendar", systemImage: "chevron.left")
                    }
                    Spacer()
                    if canEdit {
                        Button("Edit", action: onEdit)
                    }
                }
                .font(.body.weight(.medium))
                VStack(alignment: .leading, spacing: 4) {
                    Text(plan.groupName.uppercased())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(plan.title)
                        .font(.title2.bold())
                        .strikethrough(plan.cancelled)
                    Text(PlanTime.describe(plan.start, plan.end))
                        .font(.subheadline)
                    if let repeats = plan.repeatLabel {
                        Label(repeats, systemImage: "repeat")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if let location = plan.location {
                        // Tapping opens it in Apple Maps.
                        Button { onOpenURL(LocationSearch.mapsURL(for: location)) } label: {
                            Label(location, systemImage: "mappin.and.ellipse")
                                .font(.subheadline)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    if let notes = plan.notes {
                        Text(notes)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                if plan.cancelled {
                    Label("This plan was cancelled.", systemImage: "xmark.circle.fill")
                        .foregroundStyle(.red)
                } else {
                    answerButtons
                }

                Divider()
                people
                if !plan.cancelled {
                    Divider()
                    DisclosureGroup {
                        colorPicker
                    } label: {
                        HStack {
                            Text("Your color")
                            Spacer()
                            Circle().fill(Color(hex: plan.color.hex)).frame(width: 12, height: 12)
                            Text(plan.hasOwnColor ? plan.color.name : "Group default")
                                .foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                    }
                    Divider()
                }
                if canEdit {
                    CancelPlanButton(plan: plan, onCancel: onCancelPlan)
                        .disabled(isAnswering)
                }
            }
            .padding()
        }
        .modifier(ExtensionAppearance())
        .confirmationDialog(
            pendingAnswer == .going ? "Going to…" : "Can't make…",
            isPresented: Binding(get: { pendingAnswer != nil }, set: { if !$0 { pendingAnswer = nil } }),
            titleVisibility: .visible,
            presenting: pendingAnswer
        ) { response in
            Button("Just this date") { onAnswer(response, true) }
            Button("All of them") { onAnswer(response, false) }
        }
    }

    private var answerButtons: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                answerButton("Going", .going)
                answerButton("Can't make it", .notGoing)
                if isAnswering { ProgressView() }
            }
            if plan.myResponse == .going && plan.hasCalendarEventId == false {
                Label("RSVP saved. Google Calendar sync couldn’t be confirmed.", systemImage: "exclamationmark.triangle")
                    .font(.footnote)
            } else {
                Text(plan.myResponse == .going
                    ? "RSVP saved. Missing the event? Check that Coucal or Group Cal is visible in Google Calendar."
                    : "Tap Going to RSVP and request a Google Calendar sync.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func answerButton(_ label: String, _ response: PlanSummary.Response) -> some View {
        let chosen = plan.myResponse == response
        Button {
            guard !chosen else { return }
            // Repeating plans: ask whether it's this date or all of them.
            if plan.repeats { pendingAnswer = response } else { onAnswer(response, false) }
        } label: {
            HStack(spacing: 5) {
                if chosen { Image(systemName: "checkmark") }
                Text(label)
            }
            .font(.body.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(chosen ? (scheme == .dark ? Color.black : Color.white) : Color.primary)
            .background {
                RoundedRectangle(cornerRadius: 10)
                    .fill(chosen ? Color(hex: scheme == .dark ? "#96B3C9" : "#773F25") : Color.secondary.opacity(0.12))
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .disabled(isAnswering)
    }

    private var people: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(plan.repeats ? "Going on this date (\(plan.going.count))" : "Going (\(plan.going.count))")
                .font(.headline)
            Text(plan.going.isEmpty ? "Nobody yet" : names(plan.going))
                .font(.subheadline)
                .foregroundStyle(plan.going.isEmpty ? .secondary : .primary)
            if !plan.notGoing.isEmpty {
                Text("Can't make it: \(names(plan.notGoing))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func names(_ people: [PlanSummary.Person]) -> String {
        people.map { $0.isYou ? "You" : $0.name }.joined(separator: ", ")
    }

    /// Your own color for this plan, like the group colors on the website.
    private var colorPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(CalendarColors.presets) { preset in
                        let chosen = plan.color.id == preset.id
                        Button { if !chosen { onSetColor(preset.id) } } label: {
                            Circle()
                                .fill(Color(hex: preset.hex))
                                .frame(width: 30, height: 30)
                                .overlay(Circle().strokeBorder(Color.primary, lineWidth: chosen ? 2.5 : 0).padding(-4))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(preset.name)
                        .accessibilityAddTraits(chosen ? .isSelected : [])
                    }
                }
                .padding(6)
            }
            HStack {
                Text(plan.hasOwnColor
                    ? "Only you see it, here and in your Google Calendar."
                    : "Using your group color. Pick one just for this plan.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                if plan.hasOwnColor {
                    Button("Group color") { onSetColor(nil) }
                        .font(.footnote)
                }
            }
        }
    }
}
