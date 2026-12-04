import Foundation
import Testing
import WellSpentAPI
@testable import WellSpent

@Suite("PeriodReportSelection")
struct PeriodReportSelectionTests {
    private func period(_ id: String, locked: Bool = false) -> ReportsRESTMapping.Period {
        ReportsRESTMapping.Period(id: id, start: Date(), end: Date(), locked: locked, amount: nil, percentOfIncome: nil, categories: [])
    }

    private func money(_ units: Int64) -> Wellspent_V1_Money { .with { $0.units = units; $0.currency = "USD" } }

    @Test("defaults to the newest period that has figures, and honours an explicit choice")
    func selection() {
        let periods = [period("a", locked: true), period("b"), period("c")]
        #expect(PeriodReportSelection.selectedIndex(in: periods, selectedID: nil) == 2)
        #expect(PeriodReportSelection.selectedIndex(in: periods, selectedID: "b") == 1)
        #expect(PeriodReportSelection.selectedIndex(in: periods, selectedID: "gone") == 2)
        #expect(PeriodReportSelection.selectedIndex(in: [], selectedID: nil) == nil)
    }

    @Test("stepping stays inside the list")
    func stepping() {
        #expect(PeriodReportSelection.step(0, by: -1, count: 3) == nil)
        #expect(PeriodReportSelection.step(0, by: 1, count: 3) == 1)
        #expect(PeriodReportSelection.step(2, by: 1, count: 3) == nil)
    }

    @Test("what a period starts from is the previous period's running total; the first has nothing")
    func broughtIn() {
        var first = period("a"); first.leftRunningTotal = money(-500)
        let second = period("b")
        #expect(PeriodReportSelection.broughtIn(in: [first, second], at: 0) == nil)
        #expect(PeriodReportSelection.broughtIn(in: [first, second], at: 1)?.units == -500)
    }

    @Test("days left counts the last day, and is nil once the period has ended")
    func daysLeft() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let end = calendar.date(from: DateComponents(year: 2026, month: 12, day: 25))!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 15))!
        #expect(PeriodReportSelection.daysLeft(end: end, now: now, calendar: calendar) == 22)
        #expect(PeriodReportSelection.daysLeft(end: end, now: end, calendar: calendar) == 1)
        let after = calendar.date(from: DateComponents(year: 2026, month: 12, day: 26))!
        #expect(PeriodReportSelection.daysLeft(end: end, now: after, calendar: calendar) == nil)
    }

    @Test("the range reads 'Nov 26 – Dec 25'")
    func rangeLabel() {
        let calendar = Calendar.current
        let start = calendar.date(from: DateComponents(year: 2026, month: 11, day: 26))!
        let end = calendar.date(from: DateComponents(year: 2026, month: 12, day: 25))!
        #expect(PeriodReportSelection.rangeLabel(start: start, end: end, localeIdentifier: "en_US") == "Nov 26 – Dec 25")
    }
}
