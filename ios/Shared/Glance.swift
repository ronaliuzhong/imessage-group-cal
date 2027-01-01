import Foundation

/// Where someone stands at a moment: free or busy, and until when.
enum MemberStatus: Equatable, Sendable {
    /// `until` is nil when they're free for the rest of the range.
    case free(until: Date?)
    case busy(until: Date)
}

extension Availability {
    /// Members whose calendar we can read.
    var connectedMembers: [Member] { members.filter(\.connected) }

    /// Members we're "Waiting for...": in the group, calendar not connected.
    var unconnectedMembers: [Member] { members.filter { !$0.connected } }

    /// Whether `memberId` is free or busy at `moment`, and until when. Nil if
    /// we can't read their calendar or `moment` is outside the range.
    func status(of memberId: String, at moment: Date) -> MemberStatus? {
        guard members.contains(where: { $0.id == memberId && $0.connected }),
              let first = segments.firstIndex(where: { $0.start <= moment && moment < $0.end })
        else { return nil }

        // Walk forward while their status stays the same. Neighboring
        // segments differ in who's busy, but not necessarily for this person.
        let busy = segments[first].busyMemberIds.contains(memberId)
        var last = first
        while last + 1 < segments.count, segments[last + 1].busyMemberIds.contains(memberId) == busy {
            last += 1
        }
        let until = segments[last].end
        if busy { return .busy(until: until) }
        return .free(until: last == segments.count - 1 ? nil : until)
    }

    /// Who's busy during a new proposal. Nil if that time isn't loaded.
    func busyMembers(from start: Date, to end: Date) -> [Member]? {
        guard let first = segments.first, let last = segments.last,
              first.start <= start, last.end >= end
        else { return nil }
        let busyIds = Set(segments.filter { $0.start < end && $0.end > start }.flatMap(\.busyMemberIds))
        return connectedMembers.filter { busyIds.contains($0.id) }
    }

    /// When `memberId` is busy between `start` and `end`, as unbroken
    /// stretches: back-to-back segments where they're busy are joined (the
    /// segments also split whenever anyone else's status changes).
    func busyStretches(of memberId: String, from start: Date, to end: Date) -> [DateInterval] {
        var stretches: [DateInterval] = []
        for segment in segments where segment.busyMemberIds.contains(memberId) && segment.end > start && segment.start < end {
            let piece = DateInterval(start: max(segment.start, start), end: min(segment.end, end))
            if let last = stretches.last, last.end >= piece.start {
                stretches[stretches.count - 1] = DateInterval(start: last.start, end: max(last.end, piece.end))
            } else {
                stretches.append(piece)
            }
        }
        return stretches
    }

    /// How many connected members are free during `segment`.
    func freeCount(in segment: Segment) -> Int {
        connectedMembers.count - segment.busyMemberIds.count
    }
}

/// Group connected overlaps, reusing a lane as soon as its previous plan ends.
/// The grid gives very short plans a minimum height, so include it in collision tests.
struct PlanCluster: Identifiable {
    struct Entry: Identifiable {
        let plan: Availability.Plan
        let lane: Int
        var id: String { plan.id }
    }

    var id: String { entries[0].id }
    let start: Date
    private(set) var end: Date
    private(set) var entries: [Entry] = []
    private var laneEnds: [Date] = []
    var width: Int { laneEnds.count }

    static func layout(_ plans: [Availability.Plan], from top: Date, to bottom: Date,
                       minimumDuration: TimeInterval) -> [Self] {
        let visible = plans.filter { $0.end > top && $0.start < bottom }.sorted {
            ($0.start, $0.id) < ($1.start, $1.id)
        }
        var groups: [Self] = []
        for plan in visible {
            let start = max(top, plan.start)
            let end = min(bottom, max(plan.end, start.addingTimeInterval(minimumDuration)))
            if groups.last.map({ start >= $0.end }) ?? true {
                groups.append(Self(start: start, end: end))
            }
            let index = groups.count - 1
            let lane = groups[index].laneEnds.firstIndex { $0 <= start } ?? groups[index].width
            if lane == groups[index].width {
                groups[index].laneEnds.append(end)
            } else {
                groups[index].laneEnds[lane] = end
            }
            groups[index].end = max(groups[index].end, end)
            groups[index].entries.append(Entry(plan: plan, lane: lane))
        }
        return groups
    }
}

/// One in-memory week, reused only for nearby navigation.
struct WeekSnapshot {
    let userID: String
    let week: DateInterval
    let data: Availability
    let fetchedAt: TimeInterval

    func value(userID: String, groupID: String, range: DateInterval,
               now: TimeInterval) -> Availability? {
        guard self.userID == userID, data.group.id == groupID,
              now >= fetchedAt, now - fetchedAt < 30,
              range.start >= week.start, range.end <= week.end else { return nil }
        return clipped(to: range)
    }

    func clipped(to range: DateInterval) -> Availability {
        if range == week { return data }
        return Availability(group: data.group, members: data.members,
            segments: data.segments.compactMap { segment in
                let start = max(segment.start, range.start)
                let end = min(segment.end, range.end)
                guard start < end else { return nil }
                return .init(start: start, end: end, busyMemberIds: segment.busyMemberIds)
            },
            plans: data.plans.filter { $0.start < range.end && $0.end > range.start },
            upcoming: data.upcoming)
    }
}
