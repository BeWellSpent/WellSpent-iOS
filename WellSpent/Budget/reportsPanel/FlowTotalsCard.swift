import SwiftUI
import WellSpentAPI

/// Money in · out · moved for a period (canvas "Reports" page, Trends). Every figure,
/// the In and Out totals included, is the server's.
struct FlowTotalsCard: View {
    let flows: ReportsRESTMapping.Flows
    let periodLabel: String
    /// The period's left after bills and the running sum over `periodCount` periods; nil hides the section.
    var leftAfterBills: Wellspent_V1_Money? = nil
    var leftRunningTotal: Wellspent_V1_Money? = nil
    var periodCount: Int = 0
    /// The running total as the previous period ended, i.e. what this one starts from; nil when there is no earlier period shown.
    var broughtIn: Wellspent_V1_Money? = nil
    /// Owed on credit cards at this period's end, and each card with its display name.
    var cardsOwed: Wellspent_V1_Money? = nil
    var cards: [(name: String, card: ReportsRESTMapping.CardOwed)] = []
    let currencyCode: String
    let localeIdentifier: String

    private enum Direction { case inbound, outbound, card }

    var body: some View {
        HomeCard {
            HStack(alignment: .firstTextBaseline) {
                Text("Money in · out · moved").font(.footnote).foregroundStyle(.secondary)
                Spacer()
                Text(verbatim: periodLabel).font(.caption).foregroundStyle(.secondary)
            }

            HStack(alignment: .top) {
                total(Text("In"), "+" + format(flows.moneyIn), color: .green, id: "flowsMoneyIn")
                total(Text("Out"), format(flows.moneyOut), color: .primary, id: "flowsMoneyOut")
            }

            VStack(spacing: 0) {
                line(Text("Income"), sub: nil, flows.income, .inbound, icon: "arrow.down", first: true)
                line(Text("Refunds"), sub: Text("Lowered their categories"), flows.refunds, .inbound, icon: "arrow.down")
                line(Text("Transfers in"), sub: nil, flows.transfersIn, .inbound, icon: "arrow.left.arrow.right")
                line(Text("Spent"), sub: nil, flows.spent, .outbound, icon: "arrow.up")
                line(Text("Transfers out"), sub: nil, flows.transfersOut, .outbound, icon: "arrow.left.arrow.right")
                line(Text("Paid to cards"), sub: Text("Already counted as spending"), flows.paidToCards, .card, icon: "creditcard")
                if let charged = flows.cardsCharged, let owed = flows.cardsOwedChange {
                    line(Text("Charged on cards"), sub: Text("Counted when bought"), charged, .card, icon: "creditcard")
                    owedLine(owed)
                }
                if let left = leftAfterBills {
                    signedLine(Text("Left after bills"), left, id: "flowsLeftAfterBills")
                    if let broughtIn, periodCount > 1 {
                        signedLine(Text("Brought in from earlier"), broughtIn, id: "flowsBroughtIn")
                    }
                    // One period's running total is just that period's left.
                    if let running = leftRunningTotal, periodCount > 1 {
                        signedLine(Text("Over these \(periodCount) periods"), running, id: "flowsLeftRunningTotal")
                    }
                }
                if !cards.isEmpty { cardsSection }
                if let moved = flows.ownTransfers, moved.units != 0 || moved.nanos != 0 {
                    line(Text("Moved between my accounts"), sub: Text("Not spending or income"), moved, .card, icon: "arrow.left.arrow.right")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reportsFlowTotals")
    }

    private func total(_ label: Text, _ amount: String, color: Color, id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            label.font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(verbatim: amount).font(.title2.bold()).foregroundStyle(color).monospacedDigit()
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func line(_ label: Text, sub: Text?, _ amount: Wellspent_V1_Money, _ direction: Direction, icon: String, first: Bool = false) -> some View {
        let tint: Color = switch direction {
        case .inbound: .green
        case .outbound: .red
        case .card: .secondary
        }
        return VStack(spacing: 0) {
            if !first { Divider() }
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(tint.opacity(0.14), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    label.font(.subheadline)
                    if let sub { sub.font(.caption).foregroundStyle(.secondary) }
                }
                Spacer()
                Text(verbatim: (direction == .inbound ? "+" : "") + format(amount))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(direction == .inbound ? .green : (direction == .card ? .secondary : .primary))
                    .monospacedDigit()
            }
            .padding(.vertical, 6)
        }
    }

    /// What is still owed on each credit card at the period's end. A card without a figure says why instead.
    private var cardsSection: some View {
        VStack(spacing: 0) {
            if let cardsOwed {
                line(Text("Still owed on cards"), sub: Text("At the end of the period"), cardsOwed, .card, icon: "creditcard.and.123")
                    .accessibilityIdentifier("flowsCardsStillOwed")
            }
            ForEach(cards, id: \.card.paymentMethodID) { entry in
                HStack {
                    Text(verbatim: entry.name).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    switch entry.card.status {
                    case .ok:
                        if let owed = entry.card.owed {
                            Text(verbatim: format(owed)).font(.caption.weight(.semibold)).monospacedDigit()
                        }
                    case .setBalance:
                        Text("Set the amount owed in Payment Methods").font(.caption).foregroundStyle(.orange)
                    case .noPayments:
                        Text("No payments recorded").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 3)
                .accessibilityIdentifier("flowsCard_\(entry.name)")
            }
        }
    }

    /// A signed server amount: red with a minus when negative, green with a plus when positive.
    private func signedLine(_ label: Text, _ amount: Wellspent_V1_Money, id: String) -> some View {
        let negative = amount.units < 0 || amount.nanos < 0
        let zero = amount.units == 0 && amount.nanos == 0
        let magnitude = Wellspent_V1_Money.with { $0.units = abs(amount.units); $0.nanos = abs(amount.nanos); $0.currency = amount.currency }
        return VStack(spacing: 0) {
            Divider()
            HStack {
                label.font(.subheadline)
                Spacer()
                Text(verbatim: (zero ? "" : (negative ? "-" : "+")) + format(magnitude))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(zero ? Color.primary : (negative ? Color.red : Color.green))
                    .monospacedDigit()
                    .accessibilityIdentifier(id)
            }
            .padding(.vertical, 6)
        }
    }

    /// The server's signed charged-minus-paid, shown as a magnitude with the direction in words.
    @ViewBuilder
    private func owedLine(_ owed: Wellspent_V1_Money) -> some View {
        let negative = owed.units < 0 || owed.nanos < 0
        let magnitude = Wellspent_V1_Money.with { $0.units = abs(owed.units); $0.nanos = abs(owed.nanos); $0.currency = owed.currency }
        let none = owed.units == 0 && owed.nanos == 0
        line(
            Text("Owed on cards"),
            sub: none ? Text("Charged and paid matched") : (negative ? Text("Down: paid more than charged") : Text("Up: charged more than paid")),
            magnitude, .card, icon: none ? "equal" : (negative ? "arrow.down" : "arrow.up")
        )
        .accessibilityIdentifier("flowsCardsOwed")
    }

    private func format(_ money: Wellspent_V1_Money) -> String {
        MoneyFormatting.format(units: money.units, nanos: money.nanos, currencyCode: currencyCode, localeIdentifier: localeIdentifier)
    }
}
