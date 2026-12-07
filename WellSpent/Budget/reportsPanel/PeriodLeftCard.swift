import SwiftUI
import WellSpentAPI

/// What the period left over, and what it starts from, on the Reports Period tab. Every figure is
/// the server's: left after bills, the previous period's running total, and this period's running total.
struct PeriodLeftCard: View {
    let leftAfterBills: Wellspent_V1_Money
    /// Earlier card debt this period's payments cleared, and the cash left after that; nil when no card has a figure.
    var paidToEarlierDebt: Wellspent_V1_Money? = nil
    var cashAfterCardPayments: Wellspent_V1_Money? = nil
    /// What the period starts from; nil for the first period shown.
    let broughtIn: Wellspent_V1_Money?
    let available: Wellspent_V1_Money?
    let currencyCode: String
    let localeIdentifier: String

    var body: some View {
        HomeCard {
            row(Text("Left after bills"), leftAfterBills, id: "periodLeftAfterBills", emphasis: false)
            if let paid = paidToEarlierDebt, let cash = cashAfterCardPayments, !isZero(paid) {
                subRow(Text("Paid toward earlier card debt"), paid.negated, id: "periodPaidToEarlierDebt", colored: false)
                subRow(Text("Cash after card payments"), cash, id: "periodCashAfterCardPayments", colored: true)
            }
            if let broughtIn {
                row(Text("Brought in from earlier"), broughtIn, id: "periodBroughtIn", emphasis: false)
            }
            if let available {
                Divider()
                row(Text("Available"), available, id: "periodAvailable", emphasis: true)
                if isNegative(available), broughtIn != nil {
                    Label {
                        Text("Still behind from earlier periods.")
                    } icon: {
                        Image(systemName: "exclamationmark.circle")
                    }
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .accessibilityIdentifier("periodBehindNote")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("periodLeftCard")
    }

    private func row(_ label: Text, _ amount: Wellspent_V1_Money, id: String, emphasis: Bool) -> some View {
        HStack(alignment: .firstTextBaseline) {
            label.font(emphasis ? .subheadline.weight(.bold) : .subheadline)
            Spacer()
            Text(verbatim: signed(amount))
                .font(emphasis ? .title3.bold() : .subheadline.weight(.semibold))
                .foregroundStyle(color(amount))
                .monospacedDigit()
                .accessibilityIdentifier(id)
        }
    }

    private func subRow(_ label: Text, _ amount: Wellspent_V1_Money, id: String, colored: Bool) -> some View {
        HStack(alignment: .firstTextBaseline) {
            label.font(.footnote).foregroundStyle(.secondary)
            Spacer()
            Text(verbatim: signed(amount))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(colored ? color(amount) : Color.secondary)
                .monospacedDigit()
                .accessibilityIdentifier(id)
        }
        .padding(.leading, 14)
    }

    private func isNegative(_ m: Wellspent_V1_Money) -> Bool { m.units < 0 || m.nanos < 0 }
    private func isZero(_ m: Wellspent_V1_Money) -> Bool { m.units == 0 && m.nanos == 0 }

    private func color(_ m: Wellspent_V1_Money) -> Color {
        isZero(m) ? .primary : (isNegative(m) ? .red : .green)
    }

    /// "+$1,470" or "-$500": green when ahead, red when behind.
    private func signed(_ m: Wellspent_V1_Money) -> String {
        let magnitude = Wellspent_V1_Money.with { $0.units = abs(m.units); $0.nanos = abs(m.nanos); $0.currency = m.currency }
        let text = MoneyFormatting.format(units: magnitude.units, nanos: magnitude.nanos, currencyCode: currencyCode, localeIdentifier: localeIdentifier)
        return (isZero(m) ? "" : (isNegative(m) ? "-" : "+")) + text
    }
}

private extension Wellspent_V1_Money {
    var negated: Wellspent_V1_Money { .with { $0.units = -units; $0.nanos = -nanos; $0.currency = currency } }
}
