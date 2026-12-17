import Foundation
import Testing
@testable import WellSpent

@Suite("AppUpdatePolicy")
struct AppUpdatePolicyTests {
    private let policy = AppUpdatePolicy(minimumBuild: 154, updateURL: "https://apps.apple.com")

    @Test func blocksOnlyBelowTheMinimum() {
        #expect(policy.blocks(build: 153))
        #expect(!policy.blocks(build: 154))
        #expect(!policy.blocks(build: 200))
    }

    @Test func unreadableBuildNeverBlocks() {
        #expect(!policy.blocks(build: nil))
    }

    @Test func storeRoundTripsAndClears() {
        let defaults = UserDefaults(suiteName: "AppUpdatePolicyTests-\(UUID().uuidString)")!
        let store = AppUpdatePolicyStore(defaults: defaults)
        #expect(store.load() == nil)
        store.save(policy)
        #expect(store.load() == policy)
        store.save(nil)
        #expect(store.load() == nil)
    }
}

@MainActor
@Suite("AppUpdateGateViewModel")
struct AppUpdateGateViewModelTests {
    private let policy = AppUpdatePolicy(minimumBuild: 154, updateURL: "https://apps.apple.com")

    private func store() -> AppUpdatePolicyStore {
        AppUpdatePolicyStore(defaults: UserDefaults(suiteName: "AppUpdateGateTests-\(UUID().uuidString)")!)
    }

    @Test func startsDecidingWithNoCache() {
        let vm = AppUpdateGateViewModel(fetch: { nil }, store: store(), build: 153)
        #expect(vm.state == .deciding)
    }

    @Test func blocksWhenServerPolicyIsAboveTheBuild() async {
        let vm = AppUpdateGateViewModel(fetch: { policy }, store: store(), build: 153)
        await vm.load()
        #expect(vm.state == .required(policy))
    }

    @Test func allowsWhenNoPolicyOrBuildIsCurrent() async {
        let none = AppUpdateGateViewModel(fetch: { nil }, store: store(), build: 153)
        await none.load()
        #expect(none.state == .allowed)
        let current = AppUpdateGateViewModel(fetch: { policy }, store: store(), build: 154)
        await current.load()
        #expect(current.state == .allowed)
    }

    @Test func failureLetsTheAppInWhenNothingIsCached() async {
        struct Boom: Error {}
        let vm = AppUpdateGateViewModel(fetch: { throw Boom() }, store: store(), build: 153)
        await vm.load()
        #expect(vm.state == .allowed)
    }

    @Test func cachedBlockHoldsFromTheFirstFrameAndThroughFailure() async {
        struct Boom: Error {}
        let s = store()
        s.save(policy)
        let vm = AppUpdateGateViewModel(fetch: { throw Boom() }, store: s, build: 153)
        #expect(vm.state == .required(policy))
        await vm.load()
        #expect(vm.state == .required(policy))
    }

    @Test func liftedPolicyReleasesTheGateAndClearsTheCache() async {
        let s = store()
        s.save(policy)
        let vm = AppUpdateGateViewModel(fetch: { nil }, store: s, build: 153)
        await vm.load()
        #expect(vm.state == .allowed)
        #expect(s.load() == nil)
    }

    @Test func hungConnectionTimesOutAndFallsBack() async {
        let vm = AppUpdateGateViewModel(
            fetch: { try await Task.sleep(for: .seconds(30)); return nil },
            store: store(), build: 153, timeout: .milliseconds(50))
        await vm.load()
        #expect(vm.state == .allowed)
    }
}
