import Foundation
import Observation
import os
import WellSpentAPI
import WellSpentREST

/// The Review tab's Transfers side. Owned by `BudgetDetailView`, since the pending count backs the tab's badge.
@MainActor
@Observable
final class TransferSuggestionViewModel {
    private static let logger = AppLogger.logger("TransferSuggestions")

    private(set) var suggestions: [TransferSuggestionItem] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    let budgetProfileID: String
    private let restClient: WellSpentREST.Client

    init(budgetProfileID: String, restClient: WellSpentREST.Client) {
        self.budgetProfileID = budgetProfileID
        self.restClient = restClient
    }

    /// The server notifies through the review alerts, so one push refreshes both sides of Review.
    func shouldReload(for event: PushEvent) -> Bool {
        event.alertType == "review_pending" && event.budgetProfileID == budgetProfileID
    }

    func observePushEvents() async {
        await load()
        for await event in PushEventCenter.shared.subscribe() where shouldReload(for: event) {
            await load()
        }
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let output = try await restClient.listTransferSuggestions(.init(path: .init(id: budgetProfileID)))
            guard case .ok(let ok) = output, let body = try? ok.body.json else {
                errorMessage = String(localized: "Couldn't load transfers to confirm.", bundle: AppLanguageStore.currentBundle, locale: AppLanguageStore.currentLocale)
                Self.logger.error("list transfer suggestions failed budgetProfileId=\(self.budgetProfileID, privacy: .public) output=\(String(describing: output), privacy: .public)")
                return
            }
            suggestions = body.suggestions.compactMap(TransferSuggestionMapping.item(from:))
        } catch {
            errorMessage = RESTNetworkError.connectivityMessage(for: error)
                ?? String(localized: "Couldn't load transfers to confirm.", bundle: AppLanguageStore.currentBundle, locale: AppLanguageStore.currentLocale)
            Self.logger.error("list transfer suggestions failed budgetProfileId=\(self.budgetProfileID, privacy: .public) error=\(String(describing: error), privacy: .public)")
        }
    }

    /// Answers one suggestion and drops it from the list when the server accepts it. Returns whether it did.
    @discardableResult
    func resolve(_ suggestion: TransferSuggestionItem, with answer: TransferSuggestionAnswer, leaveOut: Set<String> = []) async -> Bool {
        errorMessage = nil
        do {
            let output = try await restClient.resolveTransferSuggestion(.init(
                path: .init(id: suggestion.id),
                body: .json(.init(resolution: .init(rawValue: answer.rawValue) ?? .dismiss, leaveOut: leaveOut.isEmpty ? nil : Array(leaveOut)))
            ))
            guard case .ok = output else {
                errorMessage = String(localized: "Couldn't save that answer.", bundle: AppLanguageStore.currentBundle, locale: AppLanguageStore.currentLocale)
                Self.logger.error("resolve transfer suggestion failed suggestionId=\(suggestion.id, privacy: .public) output=\(String(describing: output), privacy: .public)")
                return false
            }
            suggestions.removeAll { $0.id == suggestion.id }
            return true
        } catch {
            errorMessage = RESTNetworkError.connectivityMessage(for: error)
                ?? String(localized: "Couldn't save that answer.", bundle: AppLanguageStore.currentBundle, locale: AppLanguageStore.currentLocale)
            Self.logger.error("resolve transfer suggestion failed suggestionId=\(suggestion.id, privacy: .public) error=\(String(describing: error), privacy: .public)")
            return false
        }
    }
}
