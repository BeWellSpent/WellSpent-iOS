import Testing
import WellSpentAPI
import WellSpentREST
@testable import WellSpent

/// Covers the payment/variable partition logic (issue #76). The RPC itself
/// is an unreachable client (`http://localhost:1`, the convention here) —
/// these exercise `setStateForTesting`-seeded state, not the network call.
@Suite("TransactionsViewModel")
@MainActor
struct TransactionsViewModelTests {
    private func makeViewModel() -> TransactionsViewModel {
        TransactionsViewModel(
            budgetPeriodID: "period-1",
            budgetProfileID: "budget-1",
            currencyCode: "USD",
            localeIdentifier: "en",
            currentUserID: nil,
            restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1")
        )
    }

    private let paymentCategory = Wellspent_V1_Category.with {
        $0.id = 1
        $0.name = "Payment"
        $0.isSystem = true
        $0.systemCategory = .unspecified // card payments are a flow now, not a category (#119)
    }

    private let groceriesCategory = Wellspent_V1_Category.with {
        $0.id = 2
        $0.name = "Groceries"
    }

    private func tx(id: String, categoryID: Int32, units: Int64 = 10) -> Wellspent_V1_Transaction {
        .with {
            $0.id = id
            $0.categoryID = categoryID
            $0.amount = .with { $0.units = units; $0.currency = "USD" }
            if categoryID == paymentCategory.id { $0.flow = "payment" } // as the server sends it
        }
    }

    @Test("the Payments tab follows the flow, not the category")
    func paymentsFollowTheFlow() {
        let viewModel = makeViewModel()
        var transferInPaymentCategory = tx(id: "a", categoryID: groceriesCategory.id)
        transferInPaymentCategory.flow = "payment"
        let groceries = tx(id: "b", categoryID: groceriesCategory.id)
        viewModel.setStateForTesting(transactions: [transferInPaymentCategory, groceries], categories: [groceriesCategory])

        #expect(viewModel.paymentTransactions(reviews: []).map(\.id) == ["a"])
        #expect(viewModel.visibleTransactions(reviews: []).map(\.id) == ["b"])
    }

    @Test("a card-payment row is excluded from the Variable list")
    func visibleTransactionsExcludesPayments() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(
            transactions: [tx(id: "a", categoryID: paymentCategory.id), tx(id: "b", categoryID: groceriesCategory.id)],
            categories: [paymentCategory, groceriesCategory]
        )
        #expect(viewModel.visibleTransactions(reviews: []).map(\.id) == ["b"])
    }

    @Test("a card-payment row is included in the Payments bucket")
    func paymentTransactionsIncludesOnlyPayments() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(
            transactions: [tx(id: "a", categoryID: paymentCategory.id), tx(id: "b", categoryID: groceriesCategory.id)],
            categories: [paymentCategory, groceriesCategory]
        )
        #expect(viewModel.paymentTransactions(reviews: []).map(\.id) == ["a"])
    }

    @Test("with no Payment category resolvable, nothing is carved out of Variable")
    func noPaymentCategoryLeavesEverythingInVariable() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(
            transactions: [tx(id: "a", categoryID: 0), tx(id: "b", categoryID: groceriesCategory.id)],
            categories: [groceriesCategory]
        )
        #expect(viewModel.visibleTransactions(reviews: []).map(\.id) == ["a", "b"])
        #expect(viewModel.paymentTransactions(reviews: []).isEmpty)
    }

    private func review(transactionID: String, matchedTransactionID: String, status: String = "confirmed") -> Wellspent_V1_TransactionReview {
        .with {
            $0.transactionID = transactionID
            $0.matchedTransactionID = matchedTransactionID
            $0.status = status
        }
    }

    @Test("a Fixed transaction settled by a confirmed match is hidden; its Variable match still shows (issue #97)")
    func visibleTransactionsHidesConfirmedFixedMatch() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(
            transactions: [tx(id: "variable-1", categoryID: groceriesCategory.id), tx(id: "fixed-1", categoryID: groceriesCategory.id)],
            categories: [groceriesCategory]
        )
        let reviews = [review(transactionID: "variable-1", matchedTransactionID: "fixed-1")]

        #expect(viewModel.visibleTransactions(reviews: reviews).map(\.id) == ["variable-1"])
    }

    @Test("matchedFixedTransaction resolves the real Fixed transaction behind a confirmed match")
    func matchedFixedTransactionResolvesFromReviews() {
        let viewModel = makeViewModel()
        let fixed = tx(id: "fixed-1", categoryID: groceriesCategory.id, units: 26)
        let variable = tx(id: "variable-1", categoryID: groceriesCategory.id, units: 35)
        viewModel.setStateForTesting(transactions: [variable, fixed], categories: [groceriesCategory])
        let reviews = [review(transactionID: "variable-1", matchedTransactionID: "fixed-1")]

        #expect(viewModel.matchedFixedTransaction(for: variable, reviews: reviews)?.id == "fixed-1")
        #expect(viewModel.matchedFixedTransaction(for: fixed, reviews: reviews) == nil)
    }

    @Test("a card payment that settled a bill resolves to that bill while the bill stays hidden (#167)")
    func cardPaymentResolvesItsSettledBill() {
        let viewModel = makeViewModel()
        let bill = tx(id: "bill-1", categoryID: groceriesCategory.id, units: 60)
        let payment = tx(id: "payment-1", categoryID: paymentCategory.id, units: 60)
        viewModel.setStateForTesting(transactions: [bill, payment], categories: [groceriesCategory])
        let reviews = [review(transactionID: "payment-1", matchedTransactionID: "bill-1")]

        #expect(viewModel.matchedFixedTransaction(for: payment, reviews: reviews)?.id == "bill-1")
        #expect(viewModel.paymentTransactions(reviews: reviews).map(\.id) == ["payment-1"])
        #expect(viewModel.visibleTransactions(reviews: reviews).isEmpty)
    }

    @Test("paymentsTotalText sums only the payment rows")
    func paymentsTotalSumsCorrectly() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(
            transactions: [
                tx(id: "a", categoryID: paymentCategory.id, units: 30),
                tx(id: "b", categoryID: paymentCategory.id, units: 20),
                tx(id: "c", categoryID: groceriesCategory.id, units: 999),
            ],
            categories: [paymentCategory, groceriesCategory]
        )
        #expect(viewModel.paymentsTotalText(reviews: []) == "$50.00")
    }

    @Test("paymentsTotalText counts a pair once, keeps the sign of every other row and skips excluded ones")
    func paymentsTotalNetsRefundsAndCountsPairsOnce() {
        func paymentTx(_ id: String, units: Int64, method: String, excluded: Bool = false) -> Wellspent_V1_Transaction {
            .with {
                $0.id = id
                $0.categoryID = paymentCategory.id
                $0.flow = "payment"
                $0.amount = .with { $0.units = units; $0.currency = "USD" }
                $0.paymentMethodID = method
                $0.isExcluded = excluded
            }
        }
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(
            transactions: [
                paymentTx("out", units: 200, method: "checking"),
                paymentTx("in", units: -200, method: "visa"),
                paymentTx("charge", units: 50, method: "mp3"),
                paymentTx("charge2", units: 13, method: "mp3"),
                paymentTx("refund", units: -15, method: "mp3"),
                paymentTx("skipped", units: 999, method: "checking", excluded: true),
            ],
            categories: [paymentCategory]
        )

        // 200 (the pair, once) + 50 + 13 - 15
        #expect(viewModel.paymentsTotalText(reviews: []) == "$248.00")
    }

    @Test("paymentsTotalText reads negative when refunds outweigh payments")
    func paymentsTotalCanBeNegative() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(
            transactions: [.with {
                $0.id = "refund"
                $0.categoryID = paymentCategory.id
                $0.flow = "payment"
                $0.amount = .with { $0.units = -30; $0.currency = "USD" }
            }],
            categories: [paymentCategory]
        )

        #expect(viewModel.paymentsTotalText(reviews: []) == "-$30.00")
    }

    @Test("summary card headline counts savings; expenses and saved sit below it")
    func summaryCardCountsSavings() {
        func money(_ units: Int64) -> Wellspent_V1_Money { .with { $0.units = units; $0.currency = "USD" } }
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(transactions: [], summary: .with {
            $0.variableActualTotal = money(1000)
            $0.fixedActualTotal = money(378)
            $0.savingsActualTotal = money(150)
            $0.totalActualIncludingSavings = money(1528)
            $0.totalPlannedIncludingSavings = money(3000)
        })

        #expect(viewModel.totalText.contains("1,528"))
        #expect(viewModel.expensesText.contains("1,378"))
        #expect(viewModel.savedText.contains("150"))
        #expect(!viewModel.isOverBudget)
    }

    private func move(id: String, units: Int64, method: String, flow: String = "own_transfer", excluded: Bool = false) -> Wellspent_V1_Transaction {
        .with {
            $0.id = id
            $0.flow = flow
            $0.paymentMethodID = method
            $0.isExcluded = excluded
            $0.amount = .with { $0.units = units; $0.currency = "USD" }
        }
    }

    @Test("moves between your own accounts have their own bucket and leave Variable")
    func ownTransfersHaveTheirOwnBucket() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(
            transactions: [move(id: "out", units: 500, method: "checking"), move(id: "in", units: -500, method: "savings"), move(id: "zelle", units: 40, method: "checking", flow: "transfer")],
            categories: []
        )

        #expect(viewModel.flowTransactions(.ownTransfer, reviews: []).map(\.id).sorted() == ["in", "out"])
        #expect(viewModel.visibleTransactions(reviews: []).map(\.id) == ["zelle"])
        #expect(viewModel.paymentTransactions(reviews: []).isEmpty)
    }

    @Test("the moved total counts a paired move once and a half-seen move by its own leg")
    func ownTransfersTotal() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(
            transactions: [
                move(id: "out", units: 500, method: "checking"), move(id: "in", units: -500, method: "savings"),
                move(id: "half", units: -250, method: "savings"),
                move(id: "skipped", units: 900, method: "checking", excluded: true),
            ],
            categories: []
        )

        // 500 out, 750 in: the larger side, as Reports does.
        #expect(viewModel.ownTransfersTotalText(reviews: []) == "$750.00")
    }
}
