import SwiftUI
import WellSpentAPI

/// The period row at the top of the Reports Period tab, laid out like Home's: ‹ Nov 26 – Dec 25 › on the left
/// and the days left on the right. Tapping the dates opens the list of periods.
struct PeriodNavigator: View {
    let viewModel: ReportsViewModel
    @State private var showsPicker = false

    var body: some View {
        if let report = viewModel.periodReport,
           let index = PeriodReportSelection.selectedIndex(in: report.periods, selectedID: viewModel.selectedPeriodID) {
            let period = report.periods[index]
            HStack {
                HStack(spacing: 0) {
                    stepButton(report, index, delta: -1, systemImage: "chevron.left", label: Text("Previous period"), id: "periodPrevious")
                    Button {
                        showsPicker = true
                    } label: {
                        HStack(spacing: 4) {
                            Text(verbatim: PeriodReportSelection.rangeLabel(start: period.start, end: period.end, localeIdentifier: viewModel.localeIdentifier))
                                .font(.subheadline.weight(.semibold))
                            Image(systemName: "chevron.down").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                        }
                        .foregroundStyle(.primary)
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("periodPickerButton")
                    stepButton(report, index, delta: 1, systemImage: "chevron.right", label: Text("Next period"), id: "periodNext")
                }
                Spacer()
                status(period)
            }
            .sheet(isPresented: $showsPicker) {
                PeriodPickerSheet(viewModel: viewModel, periods: report.periods, selectedID: period.id)
            }
        }
    }

    private func stepButton(_ report: ReportsRESTMapping.Trends, _ index: Int, delta: Int, systemImage: String, label: Text, id: String) -> some View {
        let target = PeriodReportSelection.step(index, by: delta, count: report.periods.count)
        return Button {
            if let target { viewModel.selectPeriod(report.periods[target].id) }
        } label: {
            Image(systemName: systemImage)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(target == nil ? .tertiary : .secondary)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .disabled(target == nil)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder
    private func status(_ period: ReportsRESTMapping.Period) -> some View {
        if period.inProgress, let days = PeriodReportSelection.daysLeft(end: period.end) {
            Text("\(days) days left").font(.footnote).foregroundStyle(.secondary).monospacedDigit()
        } else if !period.locked {
            Text("Closed").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

/// The Reports Period tab: what the chosen period left, what is still owed on cards, and money in and out.
/// Every figure is the server's.
struct PeriodReportView: View {
    let viewModel: ReportsViewModel

    var body: some View {
        if let report = viewModel.periodReport,
           let index = PeriodReportSelection.selectedIndex(in: report.periods, selectedID: viewModel.selectedPeriodID) {
            let period = report.periods[index]
            if period.locked {
                ProLockedNote(message: Text("Older periods are Pro"))
                    .accessibilityIdentifier("periodLockedNote")
            } else {
                content(report, index: index, period: period)
            }
        } else if viewModel.isLoading {
            ProgressView().frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func content(_ report: ReportsRESTMapping.Trends, index: Int, period: ReportsRESTMapping.Period) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let left = period.leftAfterBills {
                PeriodLeftCard(
                    leftAfterBills: left,
                    paidToEarlierDebt: period.paidToEarlierDebt,
                    cashAfterCardPayments: period.cashAfterCardPayments,
                    broughtIn: PeriodReportSelection.broughtIn(in: report.periods, at: index),
                    available: period.leftRunningTotal,
                    currencyCode: viewModel.currencyCode,
                    localeIdentifier: viewModel.localeIdentifier
                )
            }
            if !period.cards.isEmpty {
                PeriodCardsCard(
                    total: period.cardsOwed,
                    entries: period.cards.map(entry),
                    currencyCode: viewModel.currencyCode,
                    localeIdentifier: viewModel.localeIdentifier
                )
            }
            if let flows = period.flows {
                FlowTotalsCard(flows: flows, currencyCode: viewModel.currencyCode, localeIdentifier: viewModel.localeIdentifier)
            }
            if !viewModel.isPro {
                ProUpsellNote()
            }
        }
    }

    private func entry(_ card: ReportsRESTMapping.CardOwed) -> PeriodCardsCard.Entry {
        let method = viewModel.paymentMethods.first { $0.id == card.paymentMethodID }
        let name = method.map { $0.alias.isEmpty ? $0.name : $0.alias } ?? ""
        let asOf = method.flatMap { $0.bankLinked && $0.hasBalanceAsOf ? $0.balanceAsOf.date : nil }
        return PeriodCardsCard.Entry(name: name, colorHex: method?.color ?? "", card: card, bankAsOf: asOf, bankLinked: method?.bankLinked ?? false)
    }
}

/// The list of periods behind the period row. Each row shows what that period ended with, so a month
/// that left you behind stands out.
struct PeriodPickerSheet: View {
    let viewModel: ReportsViewModel
    let periods: [ReportsRESTMapping.Period]
    let selectedID: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(periods.reversed(), id: \.id) { period in
                        row(period)
                    }
                } footer: {
                    Text("Available is where each period ended up, counting every period in this list before it.")
                }
            }
            .sheetChrome(Text("Choose a period")) { dismiss() }
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("periodPickerSheet")
    }

    private func row(_ period: ReportsRESTMapping.Period) -> some View {
        Button {
            guard !period.locked else { return }
            viewModel.selectPeriod(period.id)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: period.id == selectedID ? "checkmark" : (period.locked ? "lock.fill" : ""))
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(period.id == selectedID ? Color.accentColor : .secondary)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: PeriodReportSelection.rangeLabel(start: period.start, end: period.end, localeIdentifier: viewModel.localeIdentifier))
                        .font(.subheadline.weight(period.id == selectedID ? .semibold : .regular))
                    if period.inProgress { Text("So far").font(.caption).foregroundStyle(.secondary) }
                    if period.locked { Text("Pro").font(.caption).foregroundStyle(.secondary) }
                }
                Spacer()
                if let available = period.leftRunningTotal {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(verbatim: signed(available))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(available.units < 0 || available.nanos < 0 ? Color.red : Color.green)
                            .monospacedDigit()
                        Text("available").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(period.locked ? 0.55 : 1)
        .accessibilityIdentifier("periodRow_\(period.id)")
    }

    private func signed(_ m: Wellspent_V1_Money) -> String {
        let negative = m.units < 0 || m.nanos < 0
        let zero = m.units == 0 && m.nanos == 0
        let text = MoneyFormatting.format(units: abs(m.units), nanos: abs(m.nanos), currencyCode: viewModel.currencyCode, localeIdentifier: viewModel.localeIdentifier)
        return (zero ? "" : (negative ? "-" : "+")) + text
    }
}
