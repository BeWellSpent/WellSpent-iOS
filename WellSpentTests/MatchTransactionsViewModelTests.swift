import Testing
import WellSpentAPI
import WellSpentREST
@testable import WellSpent

@Suite("MatchTransactionsViewModel")
@MainActor
struct MatchTransactionsViewModelTests {
    private func makeViewModel() -> MatchTransactionsViewModel {
        MatchTransactionsViewModel(
            budgetPeriodID: "period-1",
            budgetProfileID: "profile-1",
            restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1")
        )
    }

    private func tx(id: String, units: Int64, nanos: Int32 = 0) -> Wellspent_V1_Transaction {
        .with { $0.id = id; $0.amount = .with { $0.units = units; $0.nanos = nanos } }
    }

    private func fixedTx(units: Int64, nanos: Int32 = 0) -> Wellspent_V1_Transaction {
        .with { $0.plannedAmount = .with { $0.units = units; $0.nanos = nanos } }
    }

    @Test("matchesExactly is false with nothing selected")
    func falseWhenNothingSelected() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(variableTransactions: [tx(id: "a", units: 100)], selectedIDs: [])
        #expect(!viewModel.matchesExactly(fixedTx(units: 100)))
    }

    @Test("matchesExactly is false when the total is short")
    func falseWhenShort() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(variableTransactions: [tx(id: "a", units: 80)], selectedIDs: ["a"])
        #expect(!viewModel.matchesExactly(fixedTx(units: 100)))
    }

    @Test("matchesExactly is true when several transactions sum exactly")
    func trueWhenSumMatches() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(
            variableTransactions: [
                tx(id: "a", units: 166, nanos: 670_000_000),
                tx(id: "b", units: 166, nanos: 670_000_000),
                tx(id: "c", units: 166, nanos: 660_000_000),
            ],
            selectedIDs: ["a", "b", "c"]
        )
        #expect(viewModel.matchesExactly(fixedTx(units: 500)))
    }

    @Test("matchesExactly is false when the total overshoots")
    func falseWhenOver() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(variableTransactions: [tx(id: "a", units: 120)], selectedIDs: ["a"])
        #expect(!viewModel.matchesExactly(fixedTx(units: 100)))
    }

    @Test("planGap is nil with nothing selected, so Match stays off")
    func gapNilWhenNothingSelected() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(variableTransactions: [tx(id: "a", units: 100)], selectedIDs: [])
        #expect(viewModel.planGap(for: fixedTx(units: 500)) == nil)
    }

    @Test("planGap reports how far under the plan the selection is")
    func gapUnder() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(variableTransactions: [tx(id: "a", units: 320)], selectedIDs: ["a"])
        #expect(viewModel.planGap(for: fixedTx(units: 500)) == .under((units: 180, nanos: 0)))
    }

    @Test("planGap reports how far over the plan the selection is, down to the cent")
    func gapOver() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(
            variableTransactions: [tx(id: "a", units: 320, nanos: 500_000_000), tx(id: "b", units: 300)],
            selectedIDs: ["a", "b"]
        )
        #expect(viewModel.planGap(for: fixedTx(units: 500)) == .over((units: 120, nanos: 500_000_000)))
    }

    @Test("planGap borrows across the cents when the total has fewer than the plan")
    func gapUnderAcrossCents() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(variableTransactions: [tx(id: "a", units: 99, nanos: 250_000_000)], selectedIDs: ["a"])
        #expect(viewModel.planGap(for: fixedTx(units: 100, nanos: 750_000_000)) == .under((units: 1, nanos: 500_000_000)))
    }

    @Test("planGap is exact when the selection equals the plan")
    func gapExact() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(variableTransactions: [tx(id: "a", units: 200), tx(id: "b", units: 300)], selectedIDs: ["a", "b"])
        #expect(viewModel.planGap(for: fixedTx(units: 500)) == .exact)
    }
}
