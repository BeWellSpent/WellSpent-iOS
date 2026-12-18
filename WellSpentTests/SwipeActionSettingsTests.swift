import Testing
@testable import WellSpent

@Suite("SwipeActionSettings")
struct SwipeActionSettingsTests {
    @Test("Nothing stored means the defaults, two per side")
    func defaults() {
        let settings = SwipeActionSettings()

        #expect(settings.actions(for: .spending, .leading) == [.edit, .split])
        #expect(settings.actions(for: .spending, .trailing) == [.exclude, .delete])
        #expect(settings.actions(for: .fixed, .leading) == [.markPaid, .moveToPeriod])
        #expect(settings.actions(for: .payment, .leading) == [.edit, .moveToPeriod])
        for kind in RowKind.allCases {
            for side in SwipeSide.allCases {
                #expect(settings.actions(for: kind, side).count <= SwipeActionSettings.maxPerSide)
            }
        }
    }

    @Test("A choice survives the round trip through storage, and other sides keep their defaults")
    func roundTrip() {
        var settings = SwipeActionSettings()
        settings.set([.delete, .pair], for: .spending, .trailing)

        let restored = SwipeActionSettings(json: settings.json)

        #expect(restored.actions(for: .spending, .trailing) == [.delete, .pair])
        #expect(restored.actions(for: .spending, .leading) == [.edit, .split])
    }

    @Test("Never more than two per side, no repeats, nothing the kind lacks")
    func sanitised() {
        var settings = SwipeActionSettings()
        settings.set([.edit, .edit, .split, .makeFixed, .markPaid], for: .spending, .leading)

        #expect(settings.actions(for: .spending, .leading) == [.edit, .split])

        let hostile = SwipeActionSettings(json: #"{"payment.leading":["pair","edit","bogus","moveToPeriod","delete"]}"#)
        #expect(hostile.actions(for: .payment, .leading) == [.edit, .moveToPeriod])
    }

    @Test("A side can be emptied on purpose")
    func empty() {
        var settings = SwipeActionSettings()
        settings.set([], for: .fixed, .trailing)

        #expect(SwipeActionSettings(json: settings.json).actions(for: .fixed, .trailing).isEmpty)
    }

    @Test("Garbage in storage falls back to the defaults")
    func garbage() {
        #expect(SwipeActionSettings(json: "not json").actions(for: .spending, .trailing) == [.exclude, .delete])
    }

    @Test("The hold menu lists Delete last for every kind")
    func deleteIsLast() {
        for kind in RowKind.allCases { #expect(kind.actions.last == .delete) }
    }

    @Test("Pair is offered on an unpaired row and hidden on a paired one; nothing else changes")
    func pairHiddenOnAPairedRow() {
        #expect(RowAction.pair.isOffered(onPairedRow: false))
        #expect(!RowAction.pair.isOffered(onPairedRow: true))
        for action in RowAction.allCases where action != .pair {
            #expect(action.isOffered(onPairedRow: true))
        }
    }
}
