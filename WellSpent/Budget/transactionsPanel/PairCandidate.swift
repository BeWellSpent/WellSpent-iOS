import Foundation
import WellSpentAPI

/// What the Pair sheet shows beside each bill so same-named bills can be told apart.
nonisolated enum PairCandidate {
    struct Owner: Equatable {
        let accountName: String?
        let accountColor: String
        let personName: String?
        let personColor: String
    }

    /// The account a transaction sits on and the person that account belongs to.
    static func owner(
        of transaction: Wellspent_V1_Transaction,
        paymentMethods: [Wellspent_V1_PaymentMethod],
        people: [Wellspent_V1_BudgetPerson]
    ) -> Owner {
        guard let method = paymentMethods.first(where: { !transaction.paymentMethodID.isEmpty && $0.id == transaction.paymentMethodID }) else {
            return Owner(accountName: nil, accountColor: "", personName: nil, personColor: "")
        }
        let person = method.budgetPersonID == 0 ? nil : people.first(where: { $0.id == method.budgetPersonID })
        return Owner(
            accountName: method.alias.isEmpty ? method.name : method.alias,
            accountColor: method.color,
            personName: person?.userName,
            personColor: person?.color ?? ""
        )
    }

    /// True when the bill's planned amount equals what the payment moved, ignoring direction.
    static func isSameAmount(_ transaction: Wellspent_V1_Transaction, _ candidate: Wellspent_V1_Transaction) -> Bool {
        magnitude(transaction.amount) == magnitude(candidate.plannedAmount) && magnitude(candidate.plannedAmount) != 0
    }

    /// Search covers the bill's name, its account and its person.
    static func matches(query: String, candidate: Wellspent_V1_Transaction, owner: Owner) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return true }
        return [candidate.name, owner.accountName, owner.personName]
            .contains { $0?.localizedCaseInsensitiveContains(needle) == true }
    }

    private static func magnitude(_ money: Wellspent_V1_Money) -> Int64 {
        abs(money.units) * 1_000_000_000 + Int64(abs(money.nanos))
    }
}
