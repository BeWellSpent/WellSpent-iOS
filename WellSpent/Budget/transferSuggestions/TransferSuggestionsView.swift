import SwiftUI

/// The Review tab's Transfers side: every pending suggestion, newest first.
struct TransferSuggestionsView: View {
    let viewModel: TransferSuggestionViewModel
    let currencyCode: String
    let localeIdentifier: String
    let canAnswer: Bool
    /// Lets the caller reload what the answer changed: Transactions, and anything else showing totals.
    var onAnswered: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if viewModel.suggestions.isEmpty {
                if viewModel.isLoading { ProgressView().frame(maxWidth: .infinity).padding(.top, 40) } else { empty }
            } else {
                Text("Money that moved the same day, or the same way again and again. Say whether it stayed yours. You don't need to add the other account.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                ForEach(viewModel.suggestions) { suggestion in
                    TransferSuggestionCard(
                        suggestion: suggestion, currencyCode: currencyCode, localeIdentifier: localeIdentifier, canAnswer: canAnswer
                    ) { answer in
                        if await viewModel.resolve(suggestion, with: answer) { onAnswered() }
                    }
                }
            }
            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage).font(.footnote).foregroundStyle(.red)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("transferSuggestionsList")
        // Opening this side always looks again: a pair can be created seconds before, by a sync or a typed transfer.
        .task { await viewModel.load() }
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill").font(.largeTitle).foregroundStyle(.green).accessibilityHidden(true)
            Text("No transfers to confirm").font(.headline)
            Text("When a move between accounts can't be matched, it waits here so the totals don't guess.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("transferSuggestionsEmpty")
    }
}
