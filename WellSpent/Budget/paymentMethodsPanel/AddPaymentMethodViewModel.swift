import Foundation
import Observation
import SwiftProtobuf
import WellSpentAPI
import WellSpentREST

@MainActor
@Observable
final class AddPaymentMethodViewModel {
    var name = ""
    var type: Wellspent_V1_PaymentType = .cash
    var personID: Int64 = 0
    var color = ""
    /// Today's balance: owed on a credit card, the money in a checking or savings account. Required for those (a bank-linked one gets the bank's figure instead).
    var openingBalanceText = ""

    private(set) var isSubmitting = false
    private(set) var errorMessage: String?

    private let restClient: WellSpentREST.Client

    var asksForOpeningBalance: Bool { PaymentTypeLabel.holdsBalance(type) }

    var canSubmit: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && personID != 0 && !isSubmitting
            && (!asksForOpeningBalance || MoneyInput.parseAmount(openingBalanceText) != nil)
    }

    init(restClient: WellSpentREST.Client) {
        self.restClient = restClient
    }

    func submit() async -> Wellspent_V1_PaymentMethod? {
        guard canSubmit else { return nil }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let fallback = "Couldn't create that payment method."
        // The server reads units and nanos only, so the currency code here is not significant.
        let openingBalance = asksForOpeningBalance
            ? MoneyInput.parseAmount(openingBalanceText).map { Components.Schemas.Money(units: $0.units, nanos: $0.nanos, currency: "USD") }
            : nil

        do {
            let output = try await restClient.createPaymentMethod(.init(body: .json(.init(
                name: trimmedName,
                _type: BudgetRESTMapping.restPaymentType(from: type),
                budgetPersonId: personID,
                color: color,
                openingBalance: openingBalance,
                openingBalanceDate: openingBalance == nil ? nil : SwiftProtobuf.Google_Protobuf_Timestamp(dateOnly: Date()).restDateString
            ))))
            guard case .ok(let ok) = output, let body = try? ok.body.json else {
                errorMessage = fallback
                return nil
            }
            return BudgetRESTMapping.paymentMethod(from: body.method)
        } catch {
            errorMessage = RESTNetworkError.connectivityMessage(for: error) ?? fallback
            return nil
        }
    }
}
