import Foundation

public struct ReviewSession: Codable, Hashable, Sendable {
    public var date: Date
    public var itemsBefore: Int
    public var itemsAfter: Int

    public init(date: Date, itemsBefore: Int, itemsAfter: Int) {
        self.date = date
        self.itemsBefore = itemsBefore
        self.itemsAfter = itemsAfter
    }
}

/// The weekly tidy-up habit: when it is due, and how many weeks in a row it was done.
public struct ReviewTracker: Codable, Hashable, Sendable {
    public var sessions: [ReviewSession]
    /// Day of the week the review is due, 1 = Sunday … 7 = Saturday (6 = Friday).
    public var weekday: Int

    public init(sessions: [ReviewSession] = [], weekday: Int = 6) {
        self.sessions = sessions
        self.weekday = weekday
    }

    public mutating func record(date: Date = Date(), itemsBefore: Int, itemsAfter: Int) {
        sessions.append(ReviewSession(date: date, itemsBefore: itemsBefore, itemsAfter: itemsAfter))
    }

    static func calendar(_ timeZone: TimeZone) -> Calendar {
        var c = Calendar(identifier: .iso8601)
        c.timeZone = timeZone
        return c
    }

    static func weekKey(_ date: Date, _ cal: Calendar) -> Int {
        let c = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return (c.yearForWeekOfYear ?? 0) * 100 + (c.weekOfYear ?? 0)
    }

    public func reviewedThisWeek(now: Date = Date(), timeZone: TimeZone = .current) -> Bool {
        let cal = Self.calendar(timeZone)
        let key = Self.weekKey(now, cal)
        return sessions.contains { Self.weekKey($0.date, cal) == key }
    }

    /// Weeks in a row with a review. This week counts once it is done,
    /// and does not break the streak while it is still open.
    public func streak(now: Date = Date(), timeZone: TimeZone = .current) -> Int {
        let cal = Self.calendar(timeZone)
        let done = Set(sessions.map { Self.weekKey($0.date, cal) })
        var day = now
        if !done.contains(Self.weekKey(day, cal)) {
            guard let prev = cal.date(byAdding: .weekOfYear, value: -1, to: day) else { return 0 }
            day = prev
        }
        var count = 0
        while done.contains(Self.weekKey(day, cal)) {
            count += 1
            guard let prev = cal.date(byAdding: .weekOfYear, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    /// True from the review day until the end of the week, unless already done.
    public func isDue(now: Date = Date(), timeZone: TimeZone = .current) -> Bool {
        if reviewedThisWeek(now: now, timeZone: timeZone) { return false }
        let cal = Self.calendar(timeZone)
        let today = cal.component(.weekday, from: now)
        let first = cal.firstWeekday
        let todayIndex = (today - first + 7) % 7
        let dueIndex = (weekday - first + 7) % 7
        return todayIndex >= dueIndex
    }

    public var lastReview: Date? { sessions.map(\.date).max() }
}
