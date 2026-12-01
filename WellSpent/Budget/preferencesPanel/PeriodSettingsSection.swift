import SwiftUI
import WellSpentAPI
import WellSpentREST

/// Budget-wide, Admin-only: how this budget's periods are cut. Rendered unconditionally with its
/// controls disabled until loaded — see `BudgetSettingToggleSection` for why a gated section never appears.
struct PeriodSettingsSection: View {
    let budgetProfileID: String
    let authenticatedRESTClient: WellSpentREST.Client?

    @Environment(SessionStore.self) private var session
    @State private var viewModel: PeriodSettingsViewModel?

    var body: some View {
        Section {
            Picker("Periods", selection: Binding(
                get: { viewModel?.mode ?? .calendar },
                set: { newValue in
                    guard let viewModel else { return }
                    Task { await viewModel.setMode(newValue) }
                }
            )) {
                Text("Follow my paydays").tag(PeriodSettingsViewModel.Mode.paydays)
                Text("Calendar month").tag(PeriodSettingsViewModel.Mode.calendar)
            }
            .disabled(!canEdit)
            .accessibilityIdentifier("periodModePicker")

            if viewModel?.showsCloseDay == true {
                Picker("Start the next period no later than", selection: Binding(
                    get: { viewModel?.closeDay ?? 1 },
                    set: { newValue in
                        guard let viewModel else { return }
                        Task { await viewModel.setCloseDay(newValue) }
                    }
                )) {
                    ForEach(DayOfMonthLabel.selectable, id: \.self) { day in
                        Text(DayOfMonthLabel.text(for: day)).tag(day)
                    }
                }
                .disabled(!canEdit)
                .accessibilityIdentifier("periodCloseDayPicker")
            }

            if let viewModel, !viewModel.isLoading, !viewModel.isAdmin {
                Text("Only a budget admin can change this.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let errorMessage = viewModel?.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        } header: {
            Text("Budget period")
        } footer: {
            Text("Follow my paydays keeps the period open until the paycheck marked \"Starts the budget\" arrives, or the close-by day, whichever comes first. Calendar month runs from the 1st to the last day of each month. A change applies from the next period.")
        }
        .task {
            guard let authenticatedRESTClient else { return }
            if viewModel == nil {
                viewModel = PeriodSettingsViewModel(
                    budgetProfileID: budgetProfileID,
                    currentUserID: session.userID,
                    restClient: authenticatedRESTClient
                )
            }
            await viewModel?.load()
        }
    }

    private var canEdit: Bool {
        guard let viewModel else { return false }
        return viewModel.isAdmin && !viewModel.isSaving && !viewModel.isLoading
    }
}
