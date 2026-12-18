import SwiftUI
import WellSpentAPI
import WellSpentREST

struct MarkForReviewSheet: View {
    let transaction: Wellspent_V1_Transaction
    let budgetPeriodID: String
    let budgetProfileID: String
    let currencyCode: String
    let localeIdentifier: String
    let paymentMethods: [Wellspent_V1_PaymentMethod]
    let people: [Wellspent_V1_BudgetPerson]
    let authenticatedRESTClient: WellSpentREST.Client
    let onMarked: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: MarkForReviewViewModel?
    @State private var selectedID: String?
    @State private var filter = ""
    /// Unpaid bills are far likelier to be the match, so paid ones sit behind a toggle.
    @State private var isPaidExpanded = false

    private var filteredCandidates: [Wellspent_V1_Transaction] {
        (viewModel?.fixedTransactions ?? []).filter {
            PairCandidate.matches(query: filter, candidate: $0, owner: owner(of: $0))
        }
    }

    private var unpaidCandidates: [Wellspent_V1_Transaction] { filteredCandidates.filter { !$0.isPaid } }
    private var paidCandidates: [Wellspent_V1_Transaction] { filteredCandidates.filter(\.isPaid) }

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
            .sheetChrome(Text("Pair")) { dismiss() }
            .task {
                if viewModel == nil {
                    viewModel = MarkForReviewViewModel(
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
    private func content(viewModel: MarkForReviewViewModel) -> some View {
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
        let from = owner(of: transaction)
        return VStack(alignment: .leading, spacing: 6) {
            Text("Pair this payment")
                .font(.caption).fontWeight(.semibold).foregroundStyle(.secondary).textCase(.uppercase)
            HStack(alignment: .firstTextBaseline) {
                Text(transaction.name).font(.headline)
                Spacer()
                Text(money(transaction.amount)).font(.headline).monospacedDigit()
            }
            Text(dayText(transaction)).font(.caption).foregroundStyle(.secondary)
            ownerChips(from)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        .accessibilityIdentifier("pairSourceCard")
    }

    @ViewBuilder
    private func candidateList(viewModel: MarkForReviewViewModel) -> some View {
        if viewModel.isLoading {
            ProgressView().frame(maxWidth: .infinity).padding()
        } else if filteredCandidates.isEmpty {
            (filter.isEmpty ? Text("No fixed expenses yet.") : Text("No matches."))
                .foregroundStyle(.secondary).padding()
        } else {
            if !unpaidCandidates.isEmpty {
                sectionLabel(Text("Unpaid (\(unpaidCandidates.count))"))
                ForEach(unpaidCandidates, id: \.id) { candidateRow($0) }
            }
            if !paidCandidates.isEmpty {
                Button { isPaidExpanded.toggle() } label: {
                    HStack {
                        sectionLabel(Text("Paid (\(paidCandidates.count))"))
                        Spacer()
                        Image(systemName: isPaidExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("togglePaidMarkForReviewCandidates")
                if isPaidExpanded {
                    ForEach(paidCandidates, id: \.id) { candidateRow($0, dimmed: true) }
                }
            }
        }
    }

    private func sectionLabel(_ text: Text) -> some View {
        text.font(.caption).fontWeight(.semibold).foregroundStyle(.secondary).padding(.horizontal, 4).padding(.top, 6)
    }

    private func footer(viewModel: MarkForReviewViewModel) -> some View {
        let selected = viewModel.fixedTransactions.first { $0.id == selectedID }
        return VStack(spacing: 8) {
            if let selected {
                let o = owner(of: selected)
                Text([selected.name, o.personName, o.accountName, dayText(selected)].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    .accessibilityIdentifier("pairSelectionSummary")
            }
            Button {
                guard let selected else { return }
                Task {
                    if await viewModel.markForReview(transaction: transaction, matchedTransaction: selected) {
                        onMarked()
                        dismiss()
                    }
                }
            } label: {
                HStack {
                    Text("Confirm Match")
                    if viewModel.isSubmitting {
                        Spacer()
                        ProgressView()
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(selected == nil || viewModel.isSubmitting)
            .accessibilityIdentifier("confirmMarkForReview")
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }

    @ViewBuilder
    private func ownerChips(_ o: PairCandidate.Owner) -> some View {
        HStack(spacing: 12) {
            if let account = o.accountName {
                Label { Text(account) } icon: { ColorDotView(hex: o.accountColor, diameter: 8) }
            }
            if let person = o.personName {
                Label { Text(person) } icon: { ColorDotView(hex: o.personColor, diameter: 8) }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func candidateRow(_ candidate: Wellspent_V1_Transaction, dimmed: Bool = false) -> some View {
        let isSelected = selectedID == candidate.id
        Button {
            selectedID = candidate.id
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.5))
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(candidate.name).fontWeight(.semibold).foregroundStyle(.primary)
                        if PairCandidate.isSameAmount(transaction, candidate) {
                            Text("Same amount")
                                .font(.caption2).fontWeight(.semibold)
                                .foregroundStyle(.green)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.green.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                    Text("Due \(dayText(candidate))").font(.caption).foregroundStyle(.secondary)
                    ownerChips(owner(of: candidate))
                }
                Spacer()
                Text(money(candidate.plannedAmount)).fontWeight(.semibold).monospacedDigit().foregroundStyle(.primary)
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2))
            .opacity(dimmed ? 0.6 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("markForReviewCandidate_\(candidate.name)")
    }
}

#Preview {
    MarkForReviewSheet(
        transaction: .with { $0.id = "tx-1"; $0.name = "NETFLIX.COM"; $0.amount = .with { $0.units = 15 } },
        budgetPeriodID: "preview-period",
        budgetProfileID: "preview-budget",
        currencyCode: "USD",
        localeIdentifier: "en",
        paymentMethods: [],
        people: [],
        authenticatedRESTClient: RESTClient.makePublicClient(baseURL: "http://localhost:1"),
        onMarked: {}
    )
}
