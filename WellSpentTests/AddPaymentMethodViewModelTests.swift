import Testing
import WellSpentAPI
import WellSpentREST
@testable import WellSpent

@Suite("AddPaymentMethodViewModel")
@MainActor
struct AddPaymentMethodViewModelTests {
    private func makeViewModel() -> AddPaymentMethodViewModel {
        AddPaymentMethodViewModel(
            restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1")
        )
    }

    @Test("submit requires a non-blank name and a selected owner")
    func canSubmitReflectsFormState() {
        let viewModel = makeViewModel()
        #expect(!viewModel.canSubmit)

        viewModel.name = "Chase Visa"
        #expect(!viewModel.canSubmit)

        viewModel.personID = 3
        #expect(viewModel.canSubmit)
    }

    @Test("a blank name after whitespace trimming keeps submit disabled")
    func rejectsBlankName() {
        let viewModel = makeViewModel()
        viewModel.name = "   "
        viewModel.personID = 1
        #expect(!viewModel.canSubmit)
    }

    @Test("defaults to a non-unspecified payment type")
    func defaultsToCashType() {
        let viewModel = makeViewModel()
        #expect(viewModel.type == .cash)
    }
}

@Suite("AddPaymentMethodViewModel opening balance")
@MainActor
struct AddPaymentMethodOpeningBalanceTests {
    private func credit() -> AddPaymentMethodViewModel {
        let viewModel = AddPaymentMethodViewModel(restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1"))
        viewModel.name = "Visa"
        viewModel.personID = 1
        viewModel.type = .credit
        return viewModel
    }

    @Test("a credit card needs the amount owed before it can be added")
    func creditNeedsAnAmount() {
        let viewModel = credit()
        #expect(viewModel.asksForOpeningBalance)
        #expect(!viewModel.canSubmit)

        viewModel.openingBalanceText = "0"
        #expect(viewModel.canSubmit)
        viewModel.openingBalanceText = "abc"
        #expect(!viewModel.canSubmit)
    }

    @Test("other types never ask")
    func debitDoesNotAsk() {
        let viewModel = credit()
        viewModel.type = .debit
        #expect(!viewModel.asksForOpeningBalance)
        #expect(viewModel.canSubmit)
    }
}
