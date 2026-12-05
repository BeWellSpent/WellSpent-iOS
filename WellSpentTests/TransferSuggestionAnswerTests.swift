import Foundation
import Testing
import WellSpentREST
@testable import WellSpent

@Suite("TransferSuggestionAnswer")
struct TransferSuggestionAnswerTests {
    @Test("a pair is mine or it is not")
    func pair() {
        #expect(TransferSuggestionAnswer.options(kind: .pair, direction: nil) == [.myAccounts, .dismiss])
    }

    @Test("money in can also be income or a reimbursement")
    func moneyIn() {
        #expect(TransferSuggestionAnswer.options(kind: .group, direction: .moneyIn) == [.myAccounts, .income, .refund, .dismiss])
    }

    @Test("money out is mine or spending, never income")
    func moneyOut() {
        #expect(TransferSuggestionAnswer.options(kind: .group, direction: .moneyOut) == [.myAccounts, .dismiss])
    }

    @Test("the wire values match the server's resolutions")
    func wireValues() {
        #expect(TransferSuggestionAnswer.allCases.map(\.rawValue) == ["my_accounts", "income", "refund", "dismiss"])
    }
}
