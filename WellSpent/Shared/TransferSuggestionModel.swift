import Foundation
import WellSpentAPI
import WellSpentREST

/// A transfer, or a few, the server could not place by itself. Plain values: every figure is the server's.
struct TransferSuggestionItem: Identifiable, Equatable {
    enum Kind: String { case pair, group }
    enum Direction: String { case moneyIn = "in", moneyOut = "out" }

    struct Row: Identifiable, Equatable {
        let id: String
        let name: String
        let amount: Wellspent_V1_Money
        let date: Date?
        let account: String
    }

    let id: String
    let kind: Kind
    let direction: Direction?
    let description: String
    let total: Wellspent_V1_Money
    let rows: [Row]
}

/// What a suggestion can be answered with. Pure, so the choices per kind are tested rather than drawn by hand.
nonisolated enum TransferSuggestionAnswer: String, CaseIterable {
    case myAccounts = "my_accounts"
    case income
    case refund
    case dismiss

    /// A pair is mine or not; a money-in group may also be income or a refund; money out is mine or spending.
    static func options(kind: TransferSuggestionItem.Kind, direction: TransferSuggestionItem.Direction?) -> [TransferSuggestionAnswer] {
        switch (kind, direction) {
        case (.group, .some(.moneyIn)): return [.myAccounts, .income, .refund, .dismiss]
        default: return [.myAccounts, .dismiss]
        }
    }
}

enum TransferSuggestionMapping {
    static func item(from s: Components.Schemas.TransferSuggestion) -> TransferSuggestionItem? {
        guard let kind = TransferSuggestionItem.Kind(rawValue: s.kind.rawValue) else { return nil }
        return TransferSuggestionItem(
            id: s.id, kind: kind,
            direction: s.direction.flatMap { TransferSuggestionItem.Direction(rawValue: $0.rawValue) },
            description: s.description,
            total: BudgetRESTMapping.money(from: s.total),
            rows: s.rows.map {
                TransferSuggestionItem.Row(id: $0.id, name: $0.name, amount: BudgetRESTMapping.money(from: $0.amount),
                      date: $0.date.flatMap { Google_Protobuf_Timestamp(restDate: $0)?.dateOnly }, account: $0.account)
            }
        )
    }
}
