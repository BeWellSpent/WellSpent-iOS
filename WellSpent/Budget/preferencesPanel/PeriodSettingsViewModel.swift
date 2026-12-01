import Foundation
import Observation
import os
import WellSpentAPI
import WellSpentREST

/// Backs the "Budget period" setting: calendar months, or periods that follow your paydays and
/// close on the first real starting paycheck or a close-by day, whichever comes first.
/// Admin-only, saved the moment it changes and rolled back if the server refuses.
@MainActor
@Observable
final class PeriodSettingsViewModel {
    enum Mode: String, CaseIterable {
        case paydays
        case calendar
    }

    private(set) var mode: Mode = .calendar
    private(set) var closeDay = 1
    private(set) var isMonthly = true
    private(set) var isLoading = false
    private(set) var isSaving = false
    private(set) var isAdmin = false
    var errorMessage: String?

    private static let logger = AppLogger.logger("PeriodSettings")
    private static let saveFallback = String(localized: "Couldn't save this setting.", bundle: AppLanguageStore.currentBundle, locale: AppLanguageStore.currentLocale)

    private let budgetProfileID: String
    private let currentUserID: String?
    private let restClient: WellSpentREST.Client

    init(budgetProfileID: String, currentUserID: String?, restClient: WellSpentREST.Client) {
        self.budgetProfileID = budgetProfileID
        self.currentUserID = currentUserID
        self.restClient = restClient
    }

    /// The close-by day only means something on a monthly paydays budget.
    var showsCloseDay: Bool { Self.showsCloseDay(mode: mode, isMonthly: isMonthly) }

    nonisolated static func showsCloseDay(mode: Mode, isMonthly: Bool) -> Bool { mode == .paydays && isMonthly }

    /// Sent only when it applies; the server fills in the default (the day after the starting payday) otherwise.
    nonisolated static func requestCloseDay(mode: Mode, isMonthly: Bool, closeDay: Int) -> Int32? {
        showsCloseDay(mode: mode, isMonthly: isMonthly) ? Int32(closeDay) : nil
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }

        guard let output = try? await restClient.getBudgetProfile(.init(path: .init(id: budgetProfileID))),
              case .ok(let ok) = output, let body = try? ok.body.json else {
            Self.logger.error("period settings load failed profile=\(self.budgetProfileID, privacy: .public)")
            return
        }
        let profile = body.profile
        mode = profile.periodMode?.rawValue == Mode.paydays.rawValue ? .paydays : .calendar
        closeDay = Int(profile.periodCloseDay ?? 1)
        isMonthly = profile.cycle == .monthly

        guard let peopleOutput = try? await restClient.listBudgetPeople(.init(path: .init(id: budgetProfileID))),
              case .ok(let peopleOk) = peopleOutput, let peopleBody = try? peopleOk.body.json else { return }
        isAdmin = BudgetRoleResolver.canManageUsers(
            BudgetRoleResolver.role(
                currentUserID: currentUserID,
                budgetOwnerUserID: profile.userId,
                people: peopleBody.people.map(BudgetRESTMapping.person(from:))
            )
        )
    }

    func setMode(_ newMode: Mode) async {
        guard newMode != mode else { return }
        await save(mode: newMode, closeDay: closeDay)
    }

    func setCloseDay(_ day: Int) async {
        guard day != closeDay else { return }
        await save(mode: mode, closeDay: day)
    }

    private func save(mode newMode: Mode, closeDay newDay: Int) async {
        let previous = (mode, closeDay)
        mode = newMode
        closeDay = newDay
        isSaving = true
        defer { isSaving = false }
        errorMessage = nil

        do {
            let output = try await restClient.setBudgetPeriodSettings(.init(
                path: .init(id: budgetProfileID),
                body: .json(.init(
                    periodMode: newMode == .paydays ? .paydays : .calendar,
                    periodCloseDay: Self.requestCloseDay(mode: newMode, isMonthly: isMonthly, closeDay: newDay)
                ))
            ))
            guard case .ok(let ok) = output, let body = try? ok.body.json else {
                (mode, closeDay) = previous
                errorMessage = Self.saveFallback
                return
            }
            // The server may have filled in a default close-by day.
            if let saved = body.profile.periodCloseDay { closeDay = Int(saved) }
        } catch {
            Self.logger.error("period settings save failed profile=\(self.budgetProfileID, privacy: .public) error=\(error.localizedDescription, privacy: .public)")
            (mode, closeDay) = previous
            errorMessage = RESTNetworkError.connectivityMessage(for: error) ?? Self.saveFallback
        }
    }
}
