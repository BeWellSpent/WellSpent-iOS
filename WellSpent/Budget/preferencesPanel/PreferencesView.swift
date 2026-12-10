import SwiftUI
import WellSpentREST

/// Per-person settings for one budget. Deliberately not role-gated: these are
/// the caller's own view preferences, so a Viewer changes theirs like anyone
/// else. The RPC takes no person id, so nothing here can edit someone else's.
struct PreferencesView: View {
    let budgetProfileID: String
    let authenticatedRESTClient: WellSpentREST.Client?

    @Environment(SessionStore.self) private var session
    @State private var viewModel: PreferencesViewModel?

    var body: some View {
        List {
            Section {
                NavigationLink {
                    SwipeActionsSettingsView()
                } label: {
                    Text("Swipe actions")
                }
                .accessibilityIdentifier("swipeActionsLink")
            } footer: {
                Text("Choose the quick actions shown when you swipe a transaction. Saved on this device only.")
            }

            if let viewModel {
                if viewModel.isLoading {
                    ProgressView()
                } else if !viewModel.isLinkedMember {
                    Text("Preferences are available once you're linked to this budget.")
                        .foregroundStyle(.secondary)
                } else {
                    Section {
                        chartPicker(
                            title: "Expense Plan chart",
                            caption: "Shown on the Expense Plan tab, above your planned amounts.",
                            selection: viewModel.planChart,
                            identifier: "planChartPreference"
                        ) { newValue in
                            Task { await viewModel.update(plan: newValue, overview: viewModel.overviewChart) }
                        }

                        chartPicker(
                            title: "Expense Overview chart",
                            caption: "Shown on the Expense Overview tab, above what you actually spent.",
                            selection: viewModel.overviewChart,
                            identifier: "overviewChartPreference"
                        ) { newValue in
                            Task { await viewModel.update(plan: viewModel.planChart, overview: newValue) }
                        }
                    } header: {
                        Text("Charts")
                    } footer: {
                        Text("These settings are yours alone — other people on this budget keep their own.")
                    }
                    .disabled(viewModel.isSaving)

                    Section {
                        Toggle("Match my transactions to fixed expenses", isOn: Binding(
                            get: { viewModel.manualMatchReview },
                            set: { newValue in Task { await viewModel.updateManualMatchReview(newValue) } }
                        ))
                        .accessibilityIdentifier("manualMatchReviewPreference")
                    } footer: {
                        Text(viewModel.isFree
                            ? "Available on Pro and Lifetime. Your own transactions won't be matched on the free plan, even with this on."
                            : "When you add or edit a transaction, check it against your fixed expenses for a possible match, same as bank-synced transactions.")
                    }
                    .disabled(viewModel.isSaving)
                    // Focused View's own toggle lives in the root "More" menu
                    // (`BudgetMenuSheet`), not here — it's flipped often enough
                    // that burying it a screen deeper wasn't reachable enough.
                }

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }

                // Budget-wide, Admin only — unlike the per-person settings above.
                BudgetSettingsSections(
                    budgetProfileID: budgetProfileID,
                    authenticatedRESTClient: authenticatedRESTClient
                )
            } else {
                ProgressView()
            }
        }
        .navigationTitle("Preferences")
        .task {
            guard let authenticatedRESTClient else { return }
            if viewModel == nil {
                viewModel = PreferencesViewModel(
                    budgetProfileID: budgetProfileID,
                    currentUserID: session.userID,
                    restClient: authenticatedRESTClient
                )
            }
            await viewModel?.load()
        }
    }

    /// The label is drawn above the control rather than passed to `Picker`:
    /// `.segmented` discards a picker's own label, which left two unlabelled
    /// controls stacked with nothing saying which tab each belonged to.
    private func chartPicker(
        title: LocalizedStringKey,
        caption: LocalizedStringKey,
        selection: ExpenseChartType,
        identifier: String,
        onChange: @escaping (ExpenseChartType) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.medium)
            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
            Picker(title, selection: Binding(
                get: { selection },
                set: { onChange($0) }
            )) {
                Label("Pie", systemImage: "chart.pie").tag(ExpenseChartType.pie)
                Label("Bar", systemImage: "chart.bar").tag(ExpenseChartType.bar)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityIdentifier(identifier)
        }
        .padding(.vertical, 4)
    }
}
