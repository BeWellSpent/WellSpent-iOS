import SwiftUI
import WellSpentAPI

/// What is still owed on each credit card at the end of the period. A card without a figure says why
/// instead of showing one.
struct PeriodCardsCard: View {
    struct Entry: Identifiable {
        var id: String { card.paymentMethodID }
        let name: String
        var colorHex: String = ""
        let card: ReportsRESTMapping.CardOwed
        /// When the bank last reported this card's balance; nil for a manual card or before the first report.
        let bankAsOf: Date?
        /// Linked to the bank: its balance is the bank's, never typed in.
        var bankLinked: Bool = false
    }

    let total: Wellspent_V1_Money?
    let entries: [Entry]
    let currencyCode: String
    let localeIdentifier: String

    var body: some View {
        HomeCard {
            HStack(alignment: .firstTextBaseline) {
                Text("Still owed on cards").font(.subheadline)
                Spacer()
                if let total {
                    Text(verbatim: format(total))
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .accessibilityIdentifier("periodCardsOwed")
                }
            }

            ForEach(entries) { entry in
                Divider()
                HStack {
                    HStack(spacing: 8) {
                        ColorDotView(hex: entry.colorHex, diameter: 9)
                        Text(verbatim: entry.name).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    trailing(entry)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("flowsCard_\(entry.name)")
            }

            if let asOf = entries.compactMap(\.bankAsOf).max() {
                Text("Bank balances as of \(asOf.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("periodCardsAsOf")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("periodCardsCard")
    }

    @ViewBuilder
    private func trailing(_ entry: Entry) -> some View {
        switch entry.card.status {
        case .ok:
            if let owed = entry.card.owed {
                Text(verbatim: format(owed)).font(.footnote.weight(.semibold)).monospacedDigit()
            }
        case .setBalance:
            if entry.bankLinked {
                Text("Waiting for your bank's balance").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Set the amount owed in Payment Methods").font(.caption).foregroundStyle(.orange)
            }
        case .noPayments:
            Text("No payments recorded").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func format(_ money: Wellspent_V1_Money) -> String {
        MoneyFormatting.format(units: money.units, nanos: money.nanos, currencyCode: currencyCode, localeIdentifier: localeIdentifier)
    }
}
