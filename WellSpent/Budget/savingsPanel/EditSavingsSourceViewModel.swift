import Foundation
import Observation
import WellSpentAPI
import WellSpentREST

@MainActor
@Observable
final class EditSavingsSourceViewModel {
    var name: String
    var amountText: String
    /// 0 keeps a legacy source unattributed.
    var budgetPersonID: Int64

    private(set) var isSubmitting = false
    private(set) var errorMessage: String?

    let sourceID: Int64
    let budgetProfileID: String
    let currencyCode: String

    private let restClient: WellSpentREST.Client

    var canSubmit: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && MoneyInput.parseAmount(amountText) != nil
            && !isSubmitting
    }

    init(source: Wellspent_V1_SavingsSource, currencyCode: String, restClient: WellSpentREST.Client) {
        self.sourceID = source.id
        self.budgetProfileID = source.budgetProfileID
        self.currencyCode = currencyCode
        self.name = source.name
        self.amountText = MoneyInput.formatForEditing(units: source.amount.units, nanos: source.amount.nanos)
        self.budgetPersonID = source.budgetPersonID
        self.restClient = restClient
    }

    func submit() async -> Wellspent_V1_SavingsSource? {
        guard canSubmit, let amount = MoneyInput.parseAmount(amountText) else { return nil }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        let fallback = "Couldn't save that savings source."
        let money = Wellspent_V1_Money.with {
            $0.units = amount.units
            $0.nanos = amount.nanos
            $0.currency = currencyCode
        }

        do {
            let output = try await restClient.updateSavingsSource(.init(
                path: .init(id: budgetProfileID, sourceId: sourceID),
                body: .json(.init(
                    name: name,
                    amount: BudgetRESTMapping.restMoney(from: money),
                    budgetPersonId: budgetPersonID == 0 ? nil : budgetPersonID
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
