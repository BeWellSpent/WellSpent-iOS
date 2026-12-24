import Foundation
import WellSpentAPI
import WellSpentREST

/// Converts the Plaid-domain REST schemas into the same proto messages every call site already consumes.
nonisolated enum PlaidRESTMapping {
    static func connection(from c: Components.Schemas.PlaidConnection) -> Wellspent_V1_PlaidConnection {
        .with {
            $0.id = c.id
            $0.institutionID = c.institutionId
            $0.institutionName = c.institutionName
            $0.status = c.status.rawValue
            if let lastSyncedAt = c.lastSyncedAt {
                $0.lastSyncedAt = SwiftProtobuf.Google_Protobuf_Timestamp(date: lastSyncedAt)
            }
            $0.budgetProfileID = c.budgetProfileId
            $0.ownerName = c.ownerName
            $0.isOwner = c.isOwner
            $0.syncEnabled = c.syncEnabled
            if let resyncAvailableAt = c.resyncAvailableAt {
                $0.resyncAvailableAt = SwiftProtobuf.Google_Protobuf_Timestamp(date: resyncAvailableAt)
            }
        }
    }

    /// Paused while its owner is away, or disconnected for inactivity (#141); not on the proto message, so carried beside it.
    struct Inactivity: Equatable {
        var paused = false
        var inactiveSince: Date? = nil
        var disconnectedForInactivity = false
        var disconnectedAt: Date? = nil
    }

    static func inactivity(from c: Components.Schemas.PlaidConnection) -> Inactivity {
        Inactivity(
            paused: c.pausedForInactivity ?? false,
            inactiveSince: c.inactiveSince,
            disconnectedForInactivity: c.disconnectReason == .inactivity,
            disconnectedAt: c.disconnectedAt
        )
    }

    /// A connection's accounts, import start and shared-account links (#144); not on the proto message, so carried beside it.
    /// `historyFrom` is a local calendar day (see `DateOnly`), so it formats with the device time zone.
    struct Details: Equatable {
        struct Account: Equatable { var id: String; var name: String }
        var accounts: [Account] = []
        var historyFrom: Date? = nil
        var sharesAccountsWith: [String] = []
    }

    static func details(from c: Components.Schemas.PlaidConnection) -> Details {
        Details(
            accounts: (c.accounts ?? []).map { Details.Account(id: $0.paymentMethodId, name: $0.name) },
            historyFrom: c.historyFrom.flatMap { SwiftProtobuf.Google_Protobuf_Timestamp(restDate: $0)?.dateOnly },
            sharesAccountsWith: c.sharesAccountsWith ?? []
        )
    }

    static func syncWarning(from w: Components.Schemas.BudgetSyncWarning) -> Wellspent_V1_BudgetSyncWarning {
        .with {
            $0.budgetProfileID = w.budgetProfileId
            $0.budgetName = w.budgetName
            $0.memberName = w.memberName
            $0.connectionCount = Int32(w.connectionCount)
            $0.isCurrentUser = w.isCurrentUser
        }
    }
}
