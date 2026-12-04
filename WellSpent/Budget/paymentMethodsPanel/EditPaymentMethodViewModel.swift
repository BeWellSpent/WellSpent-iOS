import Foundation
import Observation
import SwiftProtobuf
import WellSpentAPI
import WellSpentREST

/// Kept separate from `AddPaymentMethodViewModel` — payment type is
/// immutable after creation (see docs/features/transactions.md), so the
/// edit form has no type field at all, only name/alias/color.
@MainActor
@Observable
final class EditPaymentMethodViewModel {
    var name: String
    var alias: String
    var color: String
    /// What is owed on a manual credit card; blank leaves it as it is. A bank-linked card's balance is the bank's.
    var openingBalanceText: String

    let isManualCreditCard: Bool

    private(set) var isSubmitting = false
    private(set) var errorMessage: String?

    private let restClient: WellSpentREST.Client
    private let methodID: String
    private let originalOpeningBalanceText: String

    var canSubmit: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && !isSubmitting
    }

    init(method: Wellspent_V1_PaymentMethod, restClient: WellSpentREST.Client) {
        self.name = method.name
        self.alias = method.alias
        self.color = method.color
        self.isManualCreditCard = method.type == .credit && method.balanceSource != "plaid"
        let opening = method.hasBalanceOwed && method.balanceSource == "manual"
            ? MoneyInput.formatForEditing(units: method.balanceOwed.units, nanos: method.balanceOwed.nanos) : ""
        self.openingBalanceText = opening
        self.originalOpeningBalanceText = opening
        self.methodID = method.id
        self.restClient = restClient
    }

    func submit() async -> Wellspent_V1_PaymentMethod? {
        guard canSubmit else { return nil }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedAlias = alias.trimmingCharacters(in: .whitespaces)
        let fallback = "Couldn't update that payment method."

        do {
            let output = try await restClient.updatePaymentMethod(.init(
                path: .init(id: methodID),
                body: .json(.init(name: trimmedName, color: color, alias: trimmedAlias))
            ))
            guard case .ok(let ok) = output, let body = try? ok.body.json else {
                errorMessage = fallback
                return nil
            }
            var saved = BudgetRESTMapping.paymentMethod(from: body.method)
            if isManualCreditCard, openingBalanceText != originalOpeningBalanceText {
                guard let amount = MoneyInput.parseAmount(openingBalanceText) else {
                    errorMessage = "Enter the amount owed as a number."
                    return nil
                }
                let balance = try await restClient.setPaymentMethodOpeningBalance(.init(
                    path: .init(id: methodID),
                    body: .json(.init(
                        openingBalance: .init(units: amount.units, nanos: amount.nanos, currency: "USD"),
                        openingBalanceDate: Google_Protobuf_Timestamp(date: Date()).restDateString
                    ))
                ))
                guard case .ok(let balanceOK) = balance, let balanceBody = try? balanceOK.body.json else {
                    errorMessage = "Couldn't save the amount owed."
                    return nil
                }
                saved = BudgetRESTMapping.paymentMethod(from: balanceBody.method)
            }
            return saved
        } catch {
            errorMessage = RESTNetworkError.connectivityMessage(for: error) ?? fallback
            return nil
        }
    }
}
