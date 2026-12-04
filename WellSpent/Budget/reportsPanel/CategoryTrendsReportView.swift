import Charts
import SwiftUI
import WellSpentAPI

/// Spending per category across recent periods as stacked bars ($ or % of
/// income), and the biggest movers against the trailing 3-period average.
struct CategoryTrendsReportView: View {
    let viewModel: ReportsViewModel

    @State private var drillDown: ReportDrillDown?

    var body: some View {
        if let report = viewModel.trends {
            VStack(alignment: .leading, spacing: 10) {
                if let currentIndex = report.periods.lastIndex(where: { $0.flows != nil }), let flows = report.periods[currentIndex].flows {
                    let current = report.periods[currentIndex]
                    let previous = currentIndex > 0 ? report.periods[currentIndex - 1] : nil
                    let methodNames = Dictionary(uniqueKeysWithValues: viewModel.paymentMethods.map { ($0.id, $0.alias.isEmpty ? $0.name : $0.alias) })
                    FlowTotalsCard(
                        flows: flows,
                        periodLabel: periodName(current, wide: true) + (current.inProgress ? " · " + Self.soFar : ""),
                        leftAfterBills: current.leftAfterBills,
                        leftRunningTotal: current.leftRunningTotal,
                        periodCount: report.periods.filter { !$0.locked }.count,
                        broughtIn: previous?.leftRunningTotal,
                        cardsOwed: current.cardsOwed,
                        cards: current.cards.map { (name: methodNames[$0.paymentMethodID] ?? "", card: $0) },
                        currencyCode: viewModel.currencyCode,
                        localeIdentifier: viewModel.localeIdentifier
                    )
                }
                chartCard(report)

                HStack(alignment: .firstTextBaseline) {
                    HomeSectionHeader(title: Text("Biggest movers"))
                    Spacer()
                    Text("vs 3-period average").font(.caption).foregroundStyle(.secondary)
                }
                movers(report)
            }
            .sheet(item: $drillDown) { ReportTransactionsSheet(drillDown: $0, viewModel: viewModel) }
        } else if viewModel.isLoading {
            ProgressView().frame(maxWidth: .infinity)
        }
    }

    private func chartCard(_ report: ReportsRESTMapping.Trends) -> some View {
        HomeCard {
            HStack {
                ReportRangePicker(viewModel: viewModel)
                Spacer()
                PillSegmentedControl(
                    options: [(false, Text(verbatim: "$")), (true, Text(verbatim: "%"))],
                    selection: Binding(get: { viewModel.showPercent }, set: { viewModel.showPercent = $0 })
                )
                .accessibilityIdentifier("reportsUnitsPicker")
            }

            let ghost = ghostHeight(report)
            let names = Dictionary(uniqueKeysWithValues: report.periods.map { ($0.id, periodName($0)) })
            Chart {
                ForEach(report.periods, id: \.id) { period in
                    if period.locked {
                        // A locked period's amount is unknown: a ghost column at a share of the tallest real one.
                        BarMark(x: .value("Period", period.id), y: .value("Amount", ghost))
                            .foregroundStyle(Color(.tertiarySystemFill))
                            .annotation(position: .overlay, alignment: .top) {
                                Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.secondary).padding(.top, 6)
                            }
                    } else {
                        ForEach(period.categories, id: \.categoryID) { category in
                            BarMark(x: .value("Period", period.id), y: .value("Amount", value(category)))
                                .foregroundStyle(Color(hexString: viewModel.categoryColor(category.categoryID)))
                                .opacity(period.inProgress ? 0.55 : 1)
                        }
                        // The total hangs off its own invisible point at the top of the stack, not off whichever
                        // category happens to be last — that put it mid-column, or at the baseline, when that bar was small or negative.
                        PointMark(x: .value("Period", period.id), y: .value("Total", ReportsCalculations.stackTop(period.categories.map(value))))
                            .opacity(0)
                            .annotation(position: .top, spacing: 2) {
                                Text(totalLabel(period)).font(.caption2).foregroundStyle(.secondary).monospacedDigit()
                            }
                    }
                }
            }
            .chartXAxis {
                AxisMarks { mark in
                    AxisValueLabel {
                        if let id = mark.as(String.self) { Text(verbatim: names[id] ?? "") }
                    }
                }
            }
            .chartYAxis(.hidden)
            .chartLegend(.hidden)
            .frame(height: 180)
            .accessibilityLabel(Text("Spending by period"))

            if report.periods.contains(where: \.inProgress) {
                Text("The lighter column is still in progress.").font(.caption).foregroundStyle(.secondary)
            }

            legend(report)

            if !viewModel.isPro {
                ProUpsellNote()
            }
        }
    }

    private static let soFar = String(localized: "so far", bundle: AppLanguageStore.currentBundle, locale: AppLanguageStore.currentLocale)

    /// The month the period mostly covers ("Nov" for Oct 29 – Nov 25), not the month it starts in.
    private func periodName(_ period: ReportsRESTMapping.Period, wide: Bool = false) -> String {
        let date = ReportsCalculations.majorityMonthDate(start: period.start, end: period.end)
        let style = Date.FormatStyle().locale(Locale(identifier: viewModel.localeIdentifier))
        return date.formatted(wide ? style.month(.wide) : style.month(.abbreviated))
    }

    /// 60% of the tallest unlocked column, in whichever unit is showing.
    private func ghostHeight(_ report: ReportsRESTMapping.Trends) -> Double {
        let tallest = report.periods.filter { !$0.locked }.map { $0.categories.reduce(0) { $0 + value($1) } }.max() ?? 0
        return tallest > 0 ? tallest * 0.6 : 1
    }

    /// The column's total above it: "$4.6k", or the share of that period's income.
    private func totalLabel(_ period: ReportsRESTMapping.Period) -> String {
        if viewModel.showPercent {
            return period.percentOfIncome.map(ReportsCalculations.percentText) ?? ""
        }
        guard let total = period.amount else { return "" }
        return ReportsCalculations.compactMoneyText(TransactionAmountFormatting.tuple(from: total), currencyCode: viewModel.currencyCode, localeIdentifier: viewModel.localeIdentifier)
    }

    /// Percent of income when that's on and known; locked bars get a placeholder height above.
    private func value(_ category: ReportsRESTMapping.CategoryAmount) -> Double {
        if viewModel.showPercent { return category.percentOfIncome ?? 0 }
        return NSDecimalNumber(decimal: HomeOverviewCalculations.decimal(TransactionAmountFormatting.tuple(from: category.amount))).doubleValue
    }

    /// Every category drawn in any column, biggest first — not just the newest period's, which is nearly empty when it has only begun.
    private func legend(_ report: ReportsRESTMapping.Trends) -> some View {
        let columns = report.periods.filter { !$0.locked }.map { $0.categories.map { (id: $0.categoryID, value: value($0)) } }
        let ids = ReportsCalculations.legendOrder(columns)
        return CategoryLegend(items: ids.map { (name: viewModel.categoryName($0), colorHex: viewModel.categoryColor($0)) })
    }

    @ViewBuilder
    private func movers(_ report: ReportsRESTMapping.Trends) -> some View {
        if report.movers.isEmpty {
            HomeCard {
                Text("Trends appear once you have a few periods.").font(.subheadline).foregroundStyle(.secondary)
            }
        } else {
            HomeCard {
                ForEach(Array(report.movers.enumerated()), id: \.offset) { index, mover in
                    if index > 0 { Divider() }
                    Button {
                        if let periodID = report.moversPeriodID ?? report.periods.last?.id {
                            drillDown = ReportDrillDown(periodID: periodID, categoryID: mover.categoryID)
                        }
                    } label: {
                        moverRow(mover, currentMonth: (report.periods.first { $0.id == report.moversPeriodID } ?? report.periods.last).map { periodName($0) } ?? "")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("reportsMover_\(mover.categoryID)")
                }
            }
        }
    }

    private func moverRow(_ mover: ReportsRESTMapping.Mover, currentMonth: String) -> some View {
        let delta = TransactionAmountFormatting.tuple(from: mover.delta)
        let up = ReportsCalculations.isIncrease(delta)
        let tint: Color = up ? .red : .green
        let deltaText: String = {
            if viewModel.showPercent, let percent = mover.deltaPercentOfIncome {
                return (up ? "+" : "") + ReportsCalculations.percentText(percent)
            }
            let magnitude = (abs(delta.units), abs(delta.nanos))
            return (up ? "+" : "−") + format(magnitude)
        }()
        return HStack(spacing: 12) {
            Image(systemName: up ? "arrow.up" : "arrow.down")
                .font(.caption.weight(.bold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.15), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    ColorDotView(hex: viewModel.categoryColor(mover.categoryID), diameter: 8)
                    Text(viewModel.categoryName(mover.categoryID))
                }
                Text("\(format(TransactionAmountFormatting.tuple(from: mover.current))) in \(currentMonth) · \(format(TransactionAmountFormatting.tuple(from: mover.average))) average")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer()
            Text(deltaText).fontWeight(.bold).foregroundStyle(tint).monospacedDigit()
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    private func format(_ amount: (units: Int64, nanos: Int32)) -> String {
        MoneyFormatting.format(units: amount.units, nanos: amount.nanos, currencyCode: viewModel.currencyCode, localeIdentifier: viewModel.localeIdentifier)
    }
}

/// Colour dot and name for every category in the chart, wrapping to as many rows as it takes.
struct CategoryLegend: View {
    let items: [(name: String, colorHex: String)]

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), alignment: .leading)], alignment: .leading, spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 6) {
                    ColorDotView(hex: item.colorHex, diameter: 8)
                    Text(item.name).lineLimit(1)
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("reportsCategoryLegend")
    }
}
