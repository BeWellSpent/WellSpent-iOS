import SwiftUI
import WellSpentAPI
import WellSpentREST

struct MatchTransactionsSheet: View {
    let matchedTransaction: Wellspent_V1_Transaction
    let budgetPeriodID: String
    let budgetProfileID: String
    let currencyCode: String
    let localeIdentifier: String
    let paymentMethods: [Wellspent_V1_PaymentMethod]
    let people: [Wellspent_V1_BudgetPerson]
    let authenticatedRESTClient: WellSpentREST.Client
    let onMatched: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: MatchTransactionsViewModel?
    @State private var filter = ""

    private func filteredCandidates(_ viewModel: MatchTransactionsViewModel) -> [Wellspent_V1_Transaction] {
        viewModel.variableTransactions.filter {
            PairCandidate.matches(query: filter, candidate: $0, owner: owner(of: $0))
        }
    }

    private func owner(of t: Wellspent_V1_Transaction) -> PairCandidate.Owner {
        PairCandidate.owner(of: t, paymentMethods: paymentMethods, people: people)
    }

    private func money(_ value: Wellspent_V1_Money) -> String {
        MoneyFormatting.format(units: value.units, nanos: value.nanos, currencyCode: currencyCode, localeIdentifier: localeIdentifier)
    }

    private func dayText(_ t: Wellspent_V1_Transaction) -> String {
        t.date.dateOnly.formatted(.dateTime.month(.abbreviated).day().locale(Locale(identifier: localeIdentifier)))
    }

    var body: some View {
        NavigationStack {
            Group {
                if let viewModel {
                    content(viewModel: viewModel)
                } else {
                    ProgressView()
                }
            }
            .background(Color(.systemGroupedBackground))
            .sheetChrome(Text("Match Transactions")) { dismiss() }
            .task {
                if viewModel == nil {
                    viewModel = MatchTransactionsViewModel(
                        budgetPeriodID: budgetPeriodID,
                        budgetProfileID: budgetProfileID,
                        restClient: authenticatedRESTClient
                    )
                }
                await viewModel?.load()
            }
        }
    }

    @ViewBuilder
    private func content(viewModel: MatchTransactionsViewModel) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    header
                    candidateList(viewModel: viewModel)
                    if let errorMessage = viewModel.errorMessage {
                        Text(errorMessage).foregroundStyle(.red).padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal)
            }
            .searchable(text: $filter, prompt: Text("Search by name, account or person"))
            footer(viewModel: viewModel)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Match to this bill")
                .font(.caption).fontWeight(.semibold).foregroundStyle(.secondary).textCase(.uppercase)
            HStack(alignment: .firstTextBaseline) {
                Text(matchedTransaction.name).font(.headline)
                Spacer()
                Text(money(matchedTransaction.plannedAmount)).font(.headline).monospacedDigit()
            }
            Text("Planned · Due \(dayText(matchedTransaction))").font(.caption).foregroundStyle(.secondary)
            PairOwnerChips(owner: owner(of: matchedTransaction))
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        .accessibilityIdentifier("matchSourceCard")
    }

    @ViewBuilder
    private func candidateList(viewModel: MatchTransactionsViewModel) -> some View {
        let candidates = filteredCandidates(viewModel)
        if viewModel.isLoading {
            ProgressView().frame(maxWidth: .infinity).padding()
        } else if candidates.isEmpty {
            (filter.isEmpty ? Text("No variable transactions this period.") : Text("No matches."))
                .foregroundStyle(.secondary).padding()
        } else {
            ForEach(candidates, id: \.id) { candidateRow($0, viewModel: viewModel) }
        }
    }

    /// Share of the bill's planned amount the selection covers, 0...1.
    private func progress(_ viewModel: MatchTransactionsViewModel) -> Double {
        let planned = Double(matchedTransaction.plannedAmount.units) + Double(matchedTransaction.plannedAmount.nanos) / 1e9
        let total = viewModel.selectedTotal
        guard planned > 0 else { return 0 }
        return min(max((Double(total.units) + Double(total.nanos) / 1e9) / planned, 0), 1)
    }

    private func footer(viewModel: MatchTransactionsViewModel) -> some View {
        let gap = viewModel.planGap(for: matchedTransaction)
        let total = viewModel.selectedTotal
        let totalText = MoneyFormatting.format(units: total.units, nanos: total.nanos, currencyCode: currencyCode, localeIdentifier: localeIdentifier)
        return VStack(spacing: 8) {
            if let gap {
                HStack {
                    Text("Selected \(totalText) (\(viewModel.selectedIDs.count))")
                        .fontWeight(.semibold)
                        .foregroundStyle(gap == .exact ? Color.green : Color.primary)
                    Spacer()
                    gapText(gap)
                }
                .font(.footnote)
                ProgressView(value: progress(viewModel))
                    .tint(gapColor(gap))
                    .accessibilityIdentifier("matchProgress")
                if gap != .exact {
                    Text("The bill is marked paid at \(totalText).")
                        .font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("matchPaidAtNote")
                }
            }
            Button {
                Task {
                    if await viewModel.matchSelected(to: matchedTransaction) {
                        onMatched()
                        dismiss()
                    }
                }
            } label: {
                HStack {
                    Text("Match")
                    if viewModel.isSubmitting {
                        Spacer()
                        ProgressView()
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(gap == nil || viewModel.isSubmitting)
            .accessibilityIdentifier("confirmMatchTransactions")
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }

    @ViewBuilder
    private func gapText(_ gap: MatchTransactionsViewModel.PlanGap) -> some View {
        switch gap {
        case .exact:
            Text("of \(money(matchedTransaction.plannedAmount))").foregroundStyle(.secondary)
        case .under(let amount):
            Text("\(money(.with { $0.units = amount.units; $0.nanos = amount.nanos })) under")
                .fontWeight(.semibold).foregroundStyle(gapColor(gap))
        case .over(let amount):
            Text("\(money(.with { $0.units = amount.units; $0.nanos = amount.nanos })) over")
                .fontWeight(.semibold).foregroundStyle(gapColor(gap))
        }
    }

    private func gapColor(_ gap: MatchTransactionsViewModel.PlanGap) -> Color {
        switch gap {
        case .exact: return .green
        case .under: return .orange
        case .over: return .accentColor
        }
    }

    @ViewBuilder
    private func candidateRow(_ candidate: Wellspent_V1_Transaction, viewModel: MatchTransactionsViewModel) -> some View {
        let isSelected = viewModel.selectedIDs.contains(candidate.id)
        Button {
            if isSelected {
                viewModel.selectedIDs.remove(candidate.id)
            } else {
                viewModel.selectedIDs.insert(candidate.id)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.5))
                VStack(alignment: .leading, spacing: 4) {
                    Text(candidate.name).fontWeight(.semibold).foregroundStyle(.primary)
                    Text(dayText(candidate)).font(.caption).foregroundStyle(.secondary)
                    PairOwnerChips(owner: owner(of: candidate))
                }
                Spacer()
                Text(money(candidate.amount)).fontWeight(.semibold).monospacedDigit().foregroundStyle(.primary)
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("matchTransactionsCandidate_\(candidate.name)")
    }
}

#Preview {
    MatchTransactionsSheet(
        matchedTransaction: .with { $0.id = "fe-1"; $0.name = "Rent"; $0.plannedAmount = .with { $0.units = 500 } },
        budgetPeriodID: "preview-period",
        budgetProfileID: "preview-budget",
        currencyCode: "USD",
        localeIdentifier: "en",
        paymentMethods: [],
        people: [],
        authenticatedRESTClient: RESTClient.makePublicClient(baseURL: "http://localhost:1"),
        onMatched: {}
    )
}
