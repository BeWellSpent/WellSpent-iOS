import Foundation
import Observation
import os
import WellSpentAPI
import WellSpentREST

/// Fixed-row counterpart to `MarkForReviewViewModel` — multi-select instead of one.
@MainActor
@Observable
final class MatchTransactionsViewModel {
    private(set) var isLoading = false
    private(set) var isSubmitting = false
    private(set) var variableTransactions: [Wellspent_V1_Transaction] = []
    private(set) var errorMessage: String?
    var selectedIDs: Set<String> = []

    private static let logger = AppLogger.logger("MatchTransactions")

    let budgetPeriodID: String
    let budgetProfileID: String

    private let restClient: WellSpentREST.Client

    init(budgetPeriodID: String, budgetProfileID: String, restClient: WellSpentREST.Client) {
        self.budgetPeriodID = budgetPeriodID
        self.budgetProfileID = budgetProfileID
        self.restClient = restClient
    }

    var selectedTotal: (units: Int64, nanos: Int32) {
        let amounts = variableTransactions
            .filter { selectedIDs.contains($0.id) }
            .map { (units: $0.amount.units, nanos: $0.amount.nanos) }
        return TransactionAmountFormatting.sum(amounts)
    }

    /// How the selection compares with the bill's plan. Any non-empty selection can be matched: a bill may be paid for less or more.
    enum PlanGap: Equatable {
        case exact
        case under((units: Int64, nanos: Int32))
        case over((units: Int64, nanos: Int32))

        static func == (a: PlanGap, b: PlanGap) -> Bool {
            switch (a, b) {
            case (.exact, .exact): return true
            case let (.under(x), .under(y)), let (.over(x), .over(y)): return x == y
            default: return false
            }
        }
    }

    /// Nil with nothing selected.
    func planGap(for matchedTransaction: Wellspent_V1_Transaction) -> PlanGap? {
        guard !selectedIDs.isEmpty else { return nil }
        let total = selectedTotal
        let planned = matchedTransaction.plannedAmount
        let diff = (total.units - planned.units) * 1_000_000_000 + Int64(total.nanos - planned.nanos)
        guard diff != 0 else { return .exact }
        let magnitude = abs(diff)
        let amount = (units: magnitude / 1_000_000_000, nanos: Int32(magnitude % 1_000_000_000))
        return diff < 0 ? .under(amount) : .over(amount)
    }

    func matchesExactly(_ matchedTransaction: Wellspent_V1_Transaction) -> Bool {
        guard !selectedIDs.isEmpty else { return false }
        let total = selectedTotal
        return total.units == matchedTransaction.plannedAmount.units
            && total.nanos == matchedTransaction.plannedAmount.nanos
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let output = try await restClient.listTransactions(.init(query: .init(
                budgetPeriodId: budgetPeriodID,
                transactionType: BudgetRESTMapping.restExpenseType(from: TransactionsViewModel.variableTypeID)
            )))
            guard case .ok(let ok) = output, let body = try? ok.body.json else {
                Self.logger.error("match candidates load failed period=\(self.budgetPeriodID, privacy: .public)")
                errorMessage = "Couldn't load transactions."
                return
            }
            variableTransactions = body.transactions.map(BudgetRESTMapping.transaction(from:))
        } catch {
            Self.logger.error("match candidates load threw period=\(self.budgetPeriodID, privacy: .public) error=\(error.localizedDescription, privacy: .public)")
            errorMessage = RESTNetworkError.connectivityMessage(for: error) ?? "Couldn't load transactions."
        }
    }

    func setStateForTesting(variableTransactions: [Wellspent_V1_Transaction], selectedIDs: Set<String>) {
        self.variableTransactions = variableTransactions
        self.selectedIDs = selectedIDs
    }

    func matchSelected(to matchedTransaction: Wellspent_V1_Transaction) async -> Bool {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        for transactionID in selectedIDs {
            let fallback = "Couldn't match that transaction."
            do {
                guard case .ok = try await restClient.markTransactionForReview(.init(
                    path: .init(id: transactionID),
                    body: .json(.init(matchedTransactionId: matchedTransaction.id, budgetProfileId: budgetProfileID))
                )) else {
                    Self.logger.error("match rejected tx=\(transactionID, privacy: .public) bill=\(matchedTransaction.id, privacy: .public)")
                    errorMessage = fallback
                    return false
                }
            } catch {
                Self.logger.error("match threw tx=\(transactionID, privacy: .public) bill=\(matchedTransaction.id, privacy: .public) error=\(error.localizedDescription, privacy: .public)")
                errorMessage = RESTNetworkError.connectivityMessage(for: error) ?? fallback
                return false
            }
        }
        return true
    }
}
