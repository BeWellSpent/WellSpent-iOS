import Foundation
import Testing
@testable import WellSpent

@Suite("ReportsCalculations")
struct ReportsCalculationsTests {
    @Test("Free can only choose the 3-period range; Pro any")
    func ranges() {
        #expect(!ReportsCalculations.isRangeLocked(3, isPro: false))
        #expect(ReportsCalculations.isRangeLocked(6, isPro: false))
        #expect(ReportsCalculations.isRangeLocked(12, isPro: false))
        #expect(!ReportsCalculations.isRangeLocked(12, isPro: true))
    }

    @Test("A scorecard row's status: locked and in-progress win, then no plan, then the score")
    func scorecardStatus() {
        typealias C = ReportsCalculations
        #expect(C.scorecardStatus(locked: true, inProgress: true, planRecorded: true, onPlan: true) == .locked)
        #expect(C.scorecardStatus(locked: false, inProgress: true, planRecorded: true, onPlan: nil) == .inProgress)
        #expect(C.scorecardStatus(locked: false, inProgress: false, planRecorded: false, onPlan: nil) == .noPlan)
        #expect(C.scorecardStatus(locked: false, inProgress: false, planRecorded: true, onPlan: true) == .onPlan)
        #expect(C.scorecardStatus(locked: false, inProgress: false, planRecorded: true, onPlan: false) == .over)
        #expect(C.scorecardStatus(locked: false, inProgress: false, planRecorded: true, onPlan: nil) == .notScored)
    }

    @Test("Percentages keep a decimal under 10%")
    func percents() {
        #expect(ReportsCalculations.percentText(41.4) == "41%")
        #expect(ReportsCalculations.percentText(2.8) == "2.8%")
        #expect(ReportsCalculations.percentText(-3.25) == "-3.2%" || ReportsCalculations.percentText(-3.25) == "-3.3%")
    }

    @Test("Column totals are compact: thousands shortened to one decimal")
    func compactMoney() {
        #expect(ReportsCalculations.compactMoneyText((4574, 0), currencyCode: "USD", localeIdentifier: "en") == "$4.6k")
        #expect(ReportsCalculations.compactMoneyText((820, 0), currencyCode: "USD", localeIdentifier: "en") == "$820")
    }

    @Test("An increase is more spending")
    func increase() {
        #expect(ReportsCalculations.isIncrease((80, 0)))
        #expect(!ReportsCalculations.isIncrease((-64, 0)))
    }

    @Test("A period is named for the month it mostly covers")
    func majorityMonth() {
        let calendar = Calendar(identifier: .gregorian)
        func month(_ startMonth: Int, _ startDay: Int, _ endMonth: Int, _ endDay: Int) -> Int {
            let start = calendar.date(from: .init(year: 2026, month: startMonth, day: startDay))!
            let end = calendar.date(from: .init(year: 2026, month: endMonth, day: endDay))!
            return calendar.component(.month, from: ReportsCalculations.majorityMonthDate(start: start, end: end, calendar: calendar))
        }
        #expect(month(10, 29, 11, 25) == 11) // started in October, but November's budget
        #expect(month(11, 26, 12, 31) == 12)
        #expect(month(9, 29, 10, 28) == 10)
        #expect(month(11, 1, 11, 30) == 11)
    }

    @Test("A column's total sits at the top of its positive amounts, whatever order or sign the categories come in")
    func stackTop() {
        #expect(ReportsCalculations.stackTop([300, 120, -250]) == 420)
        #expect(ReportsCalculations.stackTop([-250]) == 0)
        #expect(ReportsCalculations.stackTop([]) == 0)
    }

    @Test("The legend lists every category drawn in any column, biggest first, skipping ones that net to nothing")
    func legendOrder() {
        let order = ReportsCalculations.legendOrder([
            [(id: 1, value: 100), (id: 2, value: 40)],
            [(id: 2, value: 90), (id: 3, value: -250), (id: 4, value: 0)],
        ])
        #expect(order == [2, 1])
    }
}
