import SwiftUI
import WellSpentAPI

/// Shown before Plaid Link when the caller already owns a connection on the budget (#144):
/// extend that connection instead of linking the same bank a second time.
struct ConnectBankChoiceSheet: View {
    let connections: [Wellspent_V1_PlaidConnection]
    let onAddAccounts: (Wellspent_V1_PlaidConnection) -> Void
    let onConnectDifferent: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(connections, id: \.id) { connection in
                        Button {
                            onAddAccounts(connection)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Add accounts to your \(connection.institutionName) connection")
                                    .font(.subheadline.weight(.semibold))
                                Text("Pick more \(connection.institutionName) accounts. Nothing is imported twice.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("addAccountsChoice_\(connection.id)")
                    }
                } footer: {
                    Text("A bank you already linked keeps one connection. Add more of its accounts there instead of linking it again.")
                }

                Section {
                    Button {
                        onConnectDifferent()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Connect a different bank")
                                .font(.subheadline.weight(.semibold))
                            Text("Sign in to a bank that is not listed above.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("connectDifferentBankChoice")
                }
            }
            .accessibilityIdentifier("connectBankChoiceSheet")
            .sheetChrome(Text("Connect a bank")) { dismiss() }
        }
        .presentationDetents([.medium])
    }
}

#Preview {
    ConnectBankChoiceSheet(
        connections: [.with { $0.id = "1"; $0.institutionName = "Chase" }],
        onAddAccounts: { _ in },
        onConnectDifferent: {}
    )
}
