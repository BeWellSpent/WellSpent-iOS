import Testing
import WellSpentAPI
@testable import WellSpent

@Suite("TransactionFlowKind")
struct TransactionFlowKindTests {
    private func tx(flow: String, units: Int64) -> Wellspent_V1_Transaction {
        .with { $0.flow = flow; $0.amount = .with { $0.units = units } }
    }

    @Test("reads the server's flow, falling back to the sign")
    func readsFlow() {
        #expect(TransactionFlowKind.of(tx(flow: "transfer", units: -10)) == .transfer)
        #expect(TransactionFlowKind.of(tx(flow: "", units: -10)) == .refund)
        #expect(TransactionFlowKind.of(tx(flow: "", units: 10)) == .spend)
    }

    @Test("income, payments and moves between your own accounts are left out of spending")
    func countsAsSpending() {
        #expect(TransactionFlowKind.allCases.filter { !$0.countsAsSpending } == [.income, .payment, .ownTransfer])
    }

    @Test("the server's own_transfer flow reads as moved between my accounts, in either direction")
    func ownTransfer() {
        #expect(TransactionFlowKind.of(tx(flow: "own_transfer", units: 500)) == .ownTransfer)
        #expect(TransactionFlowKind.of(tx(flow: "own_transfer", units: -500)) == .ownTransfer)
        #expect(TransactionFlowKind.fitting(.ownTransfer, moneyIn: true) == .ownTransfer)
        #expect(TransactionFlowKind.fitting(.ownTransfer, moneyIn: false) == .ownTransfer)
    }

    @Test("every flow that fits a direction is offered, payment and My accounts in both")
    func choices() {
        #expect(TransactionFlowKind.choices(moneyIn: false) == [.spend, .transfer, .payment, .ownTransfer])
        #expect(TransactionFlowKind.choices(moneyIn: true) == [.refund, .income, .transfer, .payment, .ownTransfer])
        #expect(TransactionFlowKind.fitting(.payment, moneyIn: true) == .payment)
        #expect(TransactionFlowKind.fitting(.payment, moneyIn: false) == .payment)
        #expect(TransactionFlowKind.fitting(.spend, moneyIn: true) == .refund)
        #expect(TransactionFlowKind.fitting(.income, moneyIn: false) == .spend)
    }
}
