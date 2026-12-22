import Foundation
import Testing
import WellSpentAPI
import WellSpentREST
@testable import WellSpent

@Suite("AddSavingsSourceViewModel")
@MainActor
struct AddSavingsSourceViewModelTests {
    private func makeViewModel(defaultPersonID: Int64 = 0) -> AddSavingsSourceViewModel {
        AddSavingsSourceViewModel(
            budgetProfileID: "profile-1",
            currencyCode: "USD",
            defaultPersonID: defaultPersonID,
            restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1")
        )
    }

    @Test("submit needs a name, an amount and a person; no account or payment days")
    func canSubmitReflectsFormState() {
        let viewModel = makeViewModel()
        #expect(!viewModel.canSubmit)

        viewModel.name = "Emergency Fund"
        viewModel.amountText = "200"
        #expect(!viewModel.canSubmit) // nobody picked

        viewModel.budgetPersonID = 7
        #expect(viewModel.canSubmit)
    }

    @Test("the default person is preselected")
    func defaultPersonIsPreselected() {
        let viewModel = makeViewModel(defaultPersonID: 3)
        viewModel.name = "Holiday"
        viewModel.amountText = "50"
        #expect(viewModel.budgetPersonID == 3)
        #expect(viewModel.canSubmit)
    }

    @Test("a blank name or unparseable amount blocks submit", arguments: [
        (name: "  ", amount: "200"),
        (name: "Holiday", amount: ""),
        (name: "Holiday", amount: "abc"),
    ])
    func invalidFieldsBlockSubmit(_ scenario: (name: String, amount: String)) {
        let viewModel = makeViewModel(defaultPersonID: 1)
        viewModel.name = scenario.name
        viewModel.amountText = scenario.amount
        #expect(!viewModel.canSubmit)
    }
}
