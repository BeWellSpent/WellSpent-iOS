import SwiftUI

/// The account and person a bill or payment belongs to, shared by the Pair and Match sheets.
struct PairOwnerChips: View {
    let owner: PairCandidate.Owner

    var body: some View {
        HStack(spacing: 12) {
            if let account = owner.accountName {
                Label { Text(account) } icon: { ColorDotView(hex: owner.accountColor, diameter: 8) }
            }
            if let person = owner.personName {
                Label { Text(person) } icon: { ColorDotView(hex: owner.personColor, diameter: 8) }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
