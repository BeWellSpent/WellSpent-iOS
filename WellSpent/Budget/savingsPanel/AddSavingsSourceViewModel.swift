import Foundation
import Observation
import WellSpentAPI
import WellSpentREST

@MainActor
@Observable
final class AddSavingsSourceViewModel {
    var name = ""
    var amountText = ""
    /// 0 means nobody picked yet.
    var budgetPersonID: Int64

    private(set) var isSubmitting = false
    private(set) var errorMessage: String?

    let budgetProfileID: String
    let currencyCode: String
    private let restClient: WellSpentREST.Client

    var canSubmit: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && MoneyInput.parseAmount(amountText) != nil
            && budgetPersonID != 0
            && !isSubmitting
    }

    init(budgetProfileID: String, currencyCode: String, defaultPersonID: Int64, restClient: WellSpentREST.Client) {
        self.budgetProfileID = budgetProfileID
        self.currencyCode = currencyCode
        self.budgetPersonID = defaultPersonID
        self.restClient = restClient
    }

    func submit() async -> Wellspent_V1_SavingsSource? {
        guard canSubmit, let amount = MoneyInput.parseAmount(amountText) else { return nil }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        let fallback = "Couldn't add that savings source."
        let money = Wellspent_V1_Money.with {
            $0.units = amount.units
            $0.nanos = amount.nanos
            $0.currency = currencyCode
        }

        do {
            let output = try await restClient.addSavingsSource(.init(
                path: .init(id: budgetProfileID),
                body: .json(.init(
                    name: name,
                    amount: BudgetRESTMapping.restMoney(from: money),
                    budgetPersonId: budgetPersonID
                ))
            ))
            guard case .ok(let ok) = output, let body = try? ok.body.json else {
                errorMessage = fallback
                return nil
            }
            return BudgetRESTMapping.savingsSource(from: body.source)
        } catch {
            errorMessage = RESTNetworkError.connectivityMessage(for: error) ?? fallback
            return nil
        }
    }
}
