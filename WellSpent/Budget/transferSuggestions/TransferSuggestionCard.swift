import SwiftUI
import WellSpentAPI

/// One suggestion on the Review tab's Transfers side: a pair of rows that cancel out, or a group of
/// unpaired transfers with one description. Nothing is applied until a button is tapped.
struct TransferSuggestionCard: View {
    let suggestion: TransferSuggestionItem
    let currencyCode: String
    let localeIdentifier: String
    let canAnswer: Bool
    let onAnswer: (TransferSuggestionAnswer) async -> Void

    @State private var showsRows = false
    @State private var isAnswering = false

    var body: some View {
        HomeCard {
            header
            if suggestion.kind == .pair { pairRows } else { groupSummary }
            note
            if canAnswer { answers }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("transferSuggestionCard_\(suggestion.id)")
    }

    // MARK: Pieces

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.left.arrow.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 26, height: 26)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
            (suggestion.kind == .pair ? Text("Same amount in and out") : Text("Same description, nothing to match it with"))
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            badge
        }
    }

    @ViewBuilder
    private var badge: some View {
        switch (suggestion.kind, suggestion.direction) {
        case (.group, .some(.moneyIn)): pill(Text("Money in"), tint: .green)
        case (.group, .some(.moneyOut)): pill(Text("Money out"), tint: .secondary)
        default: EmptyView()
        }
    }

    private func pill(_ text: Text, tint: Color) -> some View {
        text.font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(tint.opacity(0.14), in: Capsule())
    }

    private var pairRows: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(suggestion.rows) { row in rowView(row) }
        }
    }

    private var groupSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(suggestion.rows.count) transfers called “\(suggestion.description)”")
                        .font(.headline)
                    if let range = dateRange { Text(verbatim: range).font(.caption).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 8)
                Text(verbatim: (suggestion.direction == .moneyIn ? "+" : "") + format(suggestion.total))
                    .font(.headline)
                    .foregroundStyle(suggestion.direction == .moneyIn ? .green : .primary)
                    .monospacedDigit()
            }
            Divider()
            Button {
                showsRows.toggle()
            } label: {
                HStack {
                    (showsRows ? Text("Hide the rows") : Text("Show the \(suggestion.rows.count) rows"))
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.down").font(.caption.weight(.bold)).rotationEffect(.degrees(showsRows ? 180 : 0))
                }
                .foregroundStyle(Color.accentColor)
                .frame(minHeight: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("transferSuggestionRowsToggle_\(suggestion.id)")
            if showsRows { ForEach(suggestion.rows) { row in rowView(row) } }
        }
    }

    private func rowView(_ row: TransferSuggestionItem.Row) -> some View {
        let incoming = row.amount.units < 0 || row.amount.nanos < 0
        let magnitude = Wellspent_V1_Money.with { $0.units = abs(row.amount.units); $0.nanos = abs(row.amount.nanos); $0.currency = row.amount.currency }
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: row.name).font(.subheadline.weight(.semibold))
                Text(verbatim: [incoming ? String(localized: "Money in", bundle: AppLanguageStore.currentBundle, locale: AppLanguageStore.currentLocale)
                                         : String(localized: "Money out", bundle: AppLanguageStore.currentBundle, locale: AppLanguageStore.currentLocale),
                                row.account, row.date.map { $0.formatted(.dateTime.month(.abbreviated).day()) }]
                    .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(verbatim: (incoming ? "+" : "−") + format(magnitude))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(incoming ? .green : .primary)
                .monospacedDigit()
        }
    }

    private var note: some View {
        Group {
            if suggestion.kind == .pair {
                Text("Counted in Money in and out until you decide. “My accounts” takes both rows out of both.")
            } else if suggestion.direction == .moneyIn {
                Text("What was this money? Your answer applies to these \(suggestion.rows.count) rows only. Counted in Money in until you decide.")
            } else {
                Text("Where did this money go? Your answer applies to these \(suggestion.rows.count) rows only. Counted in Money out until you decide.")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
    }

    private var answers: some View {
        let options = TransferSuggestionAnswer.options(kind: suggestion.kind, direction: suggestion.direction)
        return VStack(spacing: 8) {
            button(.myAccounts, options: options, prominent: true)
            HStack(spacing: 8) {
                ForEach(options.filter { $0 == .income || $0 == .refund }, id: \.self) { button($0, options: options, prominent: false) }
                if suggestion.kind == .pair || suggestion.direction == .moneyOut { button(.dismiss, options: options, prominent: false) }
            }
            if suggestion.kind == .group && suggestion.direction == .moneyIn { button(.dismiss, options: options, prominent: false, plain: true) }
        }
        .disabled(isAnswering)
    }

    @ViewBuilder
    private func button(_ answer: TransferSuggestionAnswer, options: [TransferSuggestionAnswer], prominent: Bool, plain: Bool = false) -> some View {
        Button {
            Task {
                isAnswering = true
                await onAnswer(answer)
                isAnswering = false
            }
        } label: {
            label(for: answer)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(prominent ? Color.white : (plain ? Color.secondary : Color.primary))
                .background(prominent ? Color.accentColor : Color.clear, in: RoundedRectangle(cornerRadius: 12))
                .overlay { if !prominent && !plain { RoundedRectangle(cornerRadius: 12).strokeBorder(Color(.separator)) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("transferAnswer_\(answer.rawValue)_\(suggestion.id)")
    }

    private func label(for answer: TransferSuggestionAnswer) -> Text {
        switch answer {
        case .myAccounts: Text("My accounts")
        case .income: Text("Income")
        case .refund: Text("Reimbursement")
        case .dismiss:
            if suggestion.kind == .pair { Text("Spending or income") }
            else if suggestion.direction == .moneyOut { Text("Spending") }
            else { Text("Leave as it is") }
        }
    }

    // MARK: Helpers

    private var dateRange: String? {
        let dates = suggestion.rows.compactMap(\.date).sorted()
        guard let first = dates.first, let last = dates.last else { return nil }
        let style = Date.FormatStyle().locale(Locale(identifier: localeIdentifier)).month(.abbreviated).day()
        let range = first == last ? first.formatted(style) : first.formatted(style) + " – " + last.formatted(style)
        let accounts = Set(suggestion.rows.map(\.account).filter { !$0.isEmpty })
        return accounts.count == 1 ? range + " · " + (accounts.first ?? "") : range
    }

    private func format(_ money: Wellspent_V1_Money) -> String {
        MoneyFormatting.format(units: money.units, nanos: money.nanos, currencyCode: currencyCode, localeIdentifier: localeIdentifier)
    }
}
