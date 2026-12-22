import Testing
import WellSpentAPI
import WellSpentREST
@testable import WellSpent

@Suite("EditSavingsSourceViewModel")
@MainActor
struct EditSavingsSourceViewModelTests {
    private func makeSource() -> Wellspent_V1_SavingsSource {
        .with {
            $0.id = 42
            $0.budgetProfileID = "profile-1"
            $0.budgetPersonID = 5
            $0.name = "Emergency Fund"
            $0.amount = .with { $0.units = 300; $0.currency = "USD" }
            $0.paymentMethodID = "pm-1"
            $0.paymentDays = [5, 20]
        }
    }

    private func makeViewModel(source: Wellspent_V1_SavingsSource) -> EditSavingsSourceViewModel {
        EditSavingsSourceViewModel(
            source: source,
            currencyCode: "USD",
            restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1")
        )
    }

    @Test("pre-fills name, amount and person from the existing source")
    func prefillsFromExistingSource() {
        let viewModel = makeViewModel(source: makeSource())

        #expect(viewModel.name == "Emergency Fund")
        #expect(viewModel.amountText == "300")
        #expect(viewModel.budgetPersonID == 5)
    }

    @Test("legacy payment days and account never gate submit")
    func legacyFieldsDoNotGateSubmit() {
        var source = makeSource()
        source.paymentDays = [1, 10, 20] // an old count the form no longer validates
        #expect(makeViewModel(source: source).canSubmit)
    }

    @Test("a source with no person can still be saved")
    func unattributedSourceCanBeSaved() {
        var source = makeSource()
        source.budgetPersonID = 0
        #expect(makeViewModel(source: source).canSubmit)
    }

    @Test("a blank name disables submit")
    func blankNameDisablesSubmit() {
        let viewModel = makeViewModel(source: makeSource())
        viewModel.name = ""
        #expect(!viewModel.canSubmit)
    }
}
