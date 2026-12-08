import SwiftUI
import WellSpentAPI

/// The top of the Reports Period tab: left after bills (real cash once bills and cards are paid), then the cash
/// behind it, the same lines as Home. Every figure is the server's.
struct PeriodLeftCard: View {
    let leftAfterBills: Wellspent_V1_Money
    let period: ReportsRESTMapping.Period
    let currencyCode: String
    let localeIdentifier: String

    var body: some View {
        HomeCard {
            row(Text("Left after bills"), signed(leftAfterBills), color: color(leftAfterBills), id: "periodLeftAfterBills", emphasis: true)
            Divider()
            Text("Your cash").font(.caption).foregroundStyle(.secondary)
            if let checking = period.checkingBalance {
                row(Text("Checking"), format(checking), color: .primary, id: "periodChecking", emphasis: false)
                if let change = period.checkingChange {
                    row(Text("Change this period"), signed(change), color: color(change), id: "periodCheckingChange", emphasis: false)
                }
            } else {
                Label("Add the checking account your pay goes into to see your real cash.", systemImage: "building.columns")
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .accessibilityIdentifier("periodNeedsChecking")
            }
            if let savings = period.savingsBalance {
                row(Text("Savings"), format(savings), color: .primary, id: "periodSavings", emphasis: false)
            }
            if let paid = period.paidToEarlierMonths, !isZero(paid) {
                row(Text("Paid on cards for earlier months"), format(paid), color: .red, id: "periodPaidEarlier", emphasis: false)
            }
            if let before = period.paidBeforeTracking, !isZero(before) {
                row(Text("Paid on cards for spending before tracking"), format(before), color: .secondary, id: "periodPaidBeforeTracking", emphasis: false)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("periodLeftCard")
    }

    private func row(_ label: Text, _ value: String, color: Color, id: String, emphasis: Bool) -> some View {
        HStack(alignment: .firstTextBaseline) {
            label.font(emphasis ? .subheadline.weight(.bold) : .subheadline)
            Spacer()
            Text(verbatim: value)
                .font(emphasis ? .title3.bold() : .subheadline.weight(.semibold))
                .foregroundStyle(color)
                .monospacedDigit()
                .accessibilityIdentifier(id)
        }
    }

    private func isNegative(_ m: Wellspent_V1_Money) -> Bool { m.units < 0 || m.nanos < 0 }
    private func isZero(_ m: Wellspent_V1_Money) -> Bool { m.units == 0 && m.nanos == 0 }

    private func color(_ m: Wellspent_V1_Money) -> Color {
        isZero(m) ? .primary : (isNegative(m) ? .red : .green)
    }

    private func format(_ m: Wellspent_V1_Money) -> String {
        MoneyFormatting.format(units: abs(m.units), nanos: abs(m.nanos), currencyCode: currencyCode, localeIdentifier: localeIdentifier)
    }

    /// "+$1,470" or "-$500": green when ahead, red when behind.
    private func signed(_ m: Wellspent_V1_Money) -> String {
        (isZero(m) ? "" : (isNegative(m) ? "-" : "+")) + format(m)
    }
}
