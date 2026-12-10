import SwiftUI

/// Which two actions each side of a transaction row shows, per kind of row. Device-local, so no view model.
struct SwipeActionsSettingsView: View {
    @AppStorage(SwipeActionSettings.storageKey) private var swipeJSON = ""

    private var settings: SwipeActionSettings { SwipeActionSettings(json: swipeJSON) }

    var body: some View {
        List {
            Section {
                Text("Pick up to two actions for each side of a row. Hold any transaction to see every action it has.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            ForEach(RowKind.allCases) { kind in
                Section {
                    ForEach(SwipeSide.allCases) { side in
                        NavigationLink {
                            SwipeSidePickerView(kind: kind, side: side)
                        } label: {
                            HStack {
                                sideTitle(side)
                                Spacer()
                                Text(summary(kind, side)).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("swipeActionsRow_\(kind.rawValue)_\(side.rawValue)")
                    }
                } header: {
                    kindTitle(kind)
                }
            }

            Section {
                Button("Reset to defaults") { swipeJSON = "" }
                    .accessibilityIdentifier("resetSwipeActions")
            }
        }
        .navigationTitle("Swipe actions")
    }

    private func summary(_ kind: RowKind, _ side: SwipeSide) -> String {
        let actions = settings.actions(for: kind, side)
        return actions.isEmpty
            ? String(localized: "None", bundle: AppLanguageStore.currentBundle, locale: AppLanguageStore.currentLocale)
            : actions.map(\.title).joined(separator: ", ")
    }
}

/// Leading is the right swipe, trailing the left one, as the user sees them.
private func sideTitle(_ side: SwipeSide) -> Text {
    side == .leading ? Text("Swipe right") : Text("Swipe left")
}

private func kindTitle(_ kind: RowKind) -> Text {
    switch kind {
    case .spending: return Text("Spending")
    case .fixed: return Text("Fixed bills")
    case .payment: return Text("Payments")
    }
}

/// The two slots of one side. A slot can be left empty; the second never sits ahead of an empty first.
private struct SwipeSidePickerView: View {
    let kind: RowKind
    let side: SwipeSide

    @AppStorage(SwipeActionSettings.storageKey) private var swipeJSON = ""

    var body: some View {
        let current = SwipeActionSettings(json: swipeJSON).actions(for: kind, side)
        List {
            Section {
                slotPicker(index: 0, current: current)
                    .accessibilityIdentifier("swipeActionPicker_first")
                slotPicker(index: 1, current: current)
                    .accessibilityIdentifier("swipeActionPicker_second")
            }
        }
        .navigationTitle(sideTitle(side))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func slotPicker(index: Int, current: [RowAction]) -> some View {
        let other = current.indices.contains(1 - index) ? current[1 - index] : nil
        return Picker(index == 0 ? "First action" : "Second action", selection: Binding<RowAction?>(
            get: { current.indices.contains(index) ? current[index] : nil },
            set: { newValue in
                var slots: [RowAction?] = [current.indices.contains(0) ? current[0] : nil, current.indices.contains(1) ? current[1] : nil]
                slots[index] = newValue
                var settings = SwipeActionSettings(json: swipeJSON)
                settings.set(slots.compactMap { $0 }, for: kind, side)
                swipeJSON = settings.json
            }
        )) {
            Text("None").tag(RowAction?.none)
            ForEach(kind.actions.filter { $0 != other }) { action in
                Label(action.title, systemImage: action.systemImage).tag(RowAction?.some(action))
            }
        }
    }
}
