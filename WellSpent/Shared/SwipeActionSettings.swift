import Foundation
import os

/// Everything a transaction row can do. Each row kind has the subset that fits it.
nonisolated enum RowAction: String, CaseIterable, Identifiable {
    case edit, markPaid, split, makeFixed, moveToPeriod, pair, matchTransactions, exclude, delete

    var id: String { rawValue }

    /// Plain-String helper outside SwiftUI, so the locale is passed explicitly.
    var title: String {
        let locale = AppLanguageStore.currentLocale
        let bundle = AppLanguageStore.currentBundle
        switch self {
        case .edit: return String(localized: "Edit", bundle: bundle, locale: locale)
        case .markPaid: return String(localized: "Mark Paid", bundle: bundle, locale: locale)
        case .split: return String(localized: "Split", bundle: bundle, locale: locale)
        case .makeFixed: return String(localized: "Make Fixed", bundle: bundle, locale: locale)
        case .moveToPeriod: return String(localized: "Move to Period", bundle: bundle, locale: locale)
        case .pair: return String(localized: "Pair", bundle: bundle, locale: locale)
        case .matchTransactions: return String(localized: "Match Transactions", bundle: bundle, locale: locale)
        case .exclude: return String(localized: "Exclude", bundle: bundle, locale: locale)
        case .delete: return String(localized: "Delete", bundle: bundle, locale: locale)
        }
    }

    /// Pairing has nothing to do on a row that already has a confirmed match; it is undone with Unmark Paid.
    func isOffered(onPairedRow isPaired: Bool) -> Bool {
        self != .pair || !isPaired
    }

    var systemImage: String {
        switch self {
        case .edit: return "pencil"
        case .markPaid: return "checkmark.circle"
        case .split: return "arrow.triangle.branch"
        case .makeFixed: return "arrow.triangle.2.circlepath"
        case .moveToPeriod: return "calendar.badge.clock"
        case .pair: return "link"
        case .matchTransactions: return "link.badge.plus"
        case .exclude: return "eye.slash"
        case .delete: return "trash"
        }
    }
}

/// The three kinds of transaction row, each with its own set of actions.
nonisolated enum RowKind: String, CaseIterable, Identifiable {
    case spending, fixed, payment

    var id: String { rawValue }

    /// Every action this kind can have, in the order the hold menu lists them (Delete last).
    var actions: [RowAction] {
        switch self {
        case .spending: return [.edit, .split, .makeFixed, .moveToPeriod, .pair, .exclude, .delete]
        case .fixed: return [.markPaid, .moveToPeriod, .matchTransactions, .exclude, .delete]
        case .payment: return [.edit, .moveToPeriod, .exclude, .delete]
        }
    }
}

nonisolated enum SwipeSide: String, CaseIterable, Identifiable {
    case leading, trailing

    var id: String { rawValue }
}

/// Which actions each side of a row shows, at most two. Device-local (`@AppStorage` JSON), so a reinstall resets it.
nonisolated struct SwipeActionSettings: Equatable {
    static let maxPerSide = 2
    static let storageKey = "swipeActions.v1"
    private static let logger = AppLogger.logger("SwipeActions")

    private var chosen: [String: [RowAction]] = [:]

    /// Anything unreadable, unknown to the kind or beyond two falls back or is dropped, never crashes.
    init(json: String = "") {
        guard !json.isEmpty else { return }
        guard let data = json.data(using: .utf8), let raw = try? JSONDecoder().decode([String: [String]].self, from: data) else {
            Self.logger.error("swipe settings unreadable, using defaults")
            return
        }
        for kind in RowKind.allCases {
            for side in SwipeSide.allCases {
                guard let names = raw[Self.key(kind, side)] else { continue }
                var seen = Set<RowAction>()
                let actions = names.compactMap(RowAction.init(rawValue:))
                    .filter { kind.actions.contains($0) && seen.insert($0).inserted }
                chosen[Self.key(kind, side)] = Array(actions.prefix(Self.maxPerSide))
            }
        }
    }

    var json: String {
        let raw = chosen.mapValues { $0.map(\.rawValue) }
        guard let data = try? JSONEncoder().encode(raw), let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    func actions(for kind: RowKind, _ side: SwipeSide) -> [RowAction] {
        chosen[Self.key(kind, side)] ?? Self.defaults(for: kind, side)
    }

    mutating func set(_ actions: [RowAction], for kind: RowKind, _ side: SwipeSide) {
        var seen = Set<RowAction>()
        chosen[Self.key(kind, side)] = Array(actions.filter { kind.actions.contains($0) && seen.insert($0).inserted }.prefix(Self.maxPerSide))
    }

    static func defaults(for kind: RowKind, _ side: SwipeSide) -> [RowAction] {
        switch (kind, side) {
        case (.spending, .leading): return [.edit, .split]
        case (.fixed, .leading): return [.markPaid, .moveToPeriod]
        case (.payment, .leading): return [.edit, .moveToPeriod]
        case (_, .trailing): return [.exclude, .delete]
        }
    }

    private static func key(_ kind: RowKind, _ side: SwipeSide) -> String { "\(kind.rawValue).\(side.rawValue)" }
}
