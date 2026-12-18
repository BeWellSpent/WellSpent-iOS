import Testing
import WellSpentAPI
@testable import WellSpent

@Suite("PairCandidate")
struct PairCandidateTests {
    private let methods: [Wellspent_V1_PaymentMethod] = [
        .with { $0.id = "pm-1"; $0.name = "TOTAL CHECKING ···2638"; $0.color = "#2F4BD8"; $0.budgetPersonID = 1 },
        .with { $0.id = "pm-2"; $0.name = "Card"; $0.alias = "Sam's card"; $0.color = "#7A3FD0"; $0.budgetPersonID = 2 },
        .with { $0.id = "pm-3"; $0.name = "Cash" },
    ]
    private let people: [Wellspent_V1_BudgetPerson] = [
        .with { $0.id = 1; $0.userName = "Alex"; $0.color = "#0B7A4B" },
        .with { $0.id = 2; $0.userName = "Sam"; $0.color = "#C2361F" },
    ]

    private func bill(_ name: String, method: String, planned: Int64) -> Wellspent_V1_Transaction {
        .with { $0.id = name + method; $0.name = name; $0.paymentMethodID = method; $0.plannedAmount = .with { $0.units = planned } }
    }

    @Test("Two bills with the same name resolve to their own account and person")
    func ownersDiffer() {
        let a = PairCandidate.owner(of: bill("Mortgage", method: "pm-1", planned: 1840), paymentMethods: methods, people: people)
        let b = PairCandidate.owner(of: bill("Mortgage", method: "pm-2", planned: 1840), paymentMethods: methods, people: people)

        #expect(a.accountName == "TOTAL CHECKING ···2638")
        #expect(a.personName == "Alex")
        #expect(b.accountName == "Sam's card", "the alias wins over the bank's name")
        #expect(b.personName == "Sam")
        #expect(b.personColor == "#C2361F")
    }

    @Test("No payment method, or one nobody owns, leaves the missing parts empty")
    func unowned() {
        let none = PairCandidate.owner(of: bill("Rent", method: "", planned: 1), paymentMethods: methods, people: people)
        let cash = PairCandidate.owner(of: bill("Rent", method: "pm-3", planned: 1), paymentMethods: methods, people: people)

        #expect(none.accountName == nil && none.personName == nil)
        #expect(cash.accountName == "Cash" && cash.personName == nil)
    }

    @Test("Same amount ignores direction and never matches zero")
    func sameAmount() {
        let payment: Wellspent_V1_Transaction = .with { $0.amount = .with { $0.units = -1840 } }
        #expect(PairCandidate.isSameAmount(payment, bill("Mortgage", method: "pm-1", planned: 1840)))
        #expect(!PairCandidate.isSameAmount(payment, bill("Mortgage", method: "pm-1", planned: 250)))
        #expect(!PairCandidate.isSameAmount(.init(), bill("Free", method: "pm-1", planned: 0)))
    }

    @Test("Search finds a bill by name, account or person")
    func search() {
        let c = bill("Mortgage", method: "pm-2", planned: 1840)
        let owner = PairCandidate.owner(of: c, paymentMethods: methods, people: people)

        #expect(PairCandidate.matches(query: "mort", candidate: c, owner: owner))
        #expect(PairCandidate.matches(query: "sam", candidate: c, owner: owner))
        #expect(PairCandidate.matches(query: "card", candidate: c, owner: owner))
        #expect(PairCandidate.matches(query: "  ", candidate: c, owner: owner))
        #expect(!PairCandidate.matches(query: "alex", candidate: c, owner: owner))
    }
}
