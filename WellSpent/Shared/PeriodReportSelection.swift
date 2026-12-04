import Foundation
import WellSpentAPI

/// Which period the Reports "Period" tab shows, and the small facts around it. Pure: every money
/// figure is the server's, this only picks among periods and words their dates.
nonisolated enum PeriodReportSelection {
    /// The chosen period's index: the one named, else the newest that has figures (the current one).
    static func selectedIndex(in periods: [ReportsRESTMapping.Period], selectedID: String?) -> Int? {
        if let selectedID, let index = periods.firstIndex(where: { $0.id == selectedID }) { return index }
        return periods.lastIndex { !$0.locked } ?? periods.indices.last
    }

    /// One step back (-1) or forward (+1), staying inside the list.
    static func step(_ index: Int, by delta: Int, count: Int) -> Int? {
        let next = index + delta
        return (0..<count).contains(next) ? next : nil
    }

    /// What the period starts from: the running total as the period before it ended. Nil for the first
    /// period shown (nothing before it) or when that one has no figure (locked).
    static func broughtIn(in periods: [ReportsRESTMapping.Period], at index: Int) -> Wellspent_V1_Money? {
        guard index > 0 else { return nil }
        return periods[index - 1].leftRunningTotal
    }

    /// Whole days from `now` to the period's last day, counting that day; nil once it has ended.
    static func daysLeft(end: Date, now: Date = Date(), calendar: Calendar = .current) -> Int? {
        let today = calendar.startOfDay(for: now)
        let last = calendar.startOfDay(for: end)
        guard let days = calendar.dateComponents([.day], from: today, to: last).day, days >= 0 else { return nil }
        return days + 1
    }

    /// "Nov 26 – Dec 25".
    static func rangeLabel(start: Date, end: Date, localeIdentifier: String) -> String {
        let style = Date.FormatStyle().locale(Locale(identifier: localeIdentifier)).month(.abbreviated).day()
        return start.formatted(style) + " – " + end.formatted(style)
    }
}
