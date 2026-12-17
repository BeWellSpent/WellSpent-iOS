import Foundation
import Observation
import WellSpentREST
import os

/// Decides whether this build may run. Nothing but a spinner renders until the
/// first decision, so an outdated build never shows (or acts on) any content.
@MainActor
@Observable
final class AppUpdateGateViewModel {
    enum State: Equatable {
        case deciding
        case allowed
        case required(AppUpdatePolicy)
    }

    private(set) var state: State

    private let fetch: () async throws -> AppUpdatePolicy?
    private let store: AppUpdatePolicyStore
    private let build: Int?
    private let timeout: Duration

    private static let logger = AppLogger.logger("AppUpdateGate")

    /// `timeout` caps a hung connection; an unreachable network fails at once.
    init(
        fetch: @escaping () async throws -> AppUpdatePolicy?,
        store: AppUpdatePolicyStore = AppUpdatePolicyStore(),
        build: Int? = AppUpdatePolicy.currentBuild,
        timeout: Duration = .seconds(3)
    ) {
        self.fetch = fetch
        self.store = store
        self.build = build
        self.timeout = timeout
        // A block seen last time holds from the first frame, even offline.
        if let cached = store.load(), cached.blocks(build: build) {
            state = .required(cached)
        } else {
            state = .deciding
        }
    }

    convenience init(publicClient: WellSpentREST.Client) {
        #if DEBUG
        // UI tests: `-uiTestMinimumBuild <n>` enforces n without a backend.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-uiTestMinimumBuild"), i + 1 < args.count, let minimum = Int(args[i + 1]) {
            self.init(fetch: { AppUpdatePolicy(minimumBuild: minimum, updateURL: "https://apps.apple.com") },
                      store: AppUpdatePolicyStore(defaults: UserDefaults(suiteName: "uiTestAppUpdate") ?? .standard))
            return
        }
        #endif
        self.init(fetch: {
            try await publicClient.iosVersionPolicy().flatMap {
                AppUpdatePolicy(minimumBuild: Int($0.minimumBuild), updateURL: $0.updateUrl)
            }
        })
    }

    /// Checks the server. Any failure falls back to the cached policy (already
    /// reflected in `state` if it blocks), else lets the app in.
    func load() async {
        do {
            let policy = try await fetchWithTimeout()
            store.save(policy)
            apply(policy)
        } catch {
            Self.logger.error("appUpdate.check failed build=\(self.build ?? -1, privacy: .public) error=\(error.localizedDescription, privacy: .public)")
            if state == .deciding { state = .allowed }
        }
    }

    private func apply(_ policy: AppUpdatePolicy?) {
        if let policy, policy.blocks(build: build) {
            Self.logger.notice("appUpdate.required build=\(self.build ?? -1, privacy: .public) minimum=\(policy.minimumBuild, privacy: .public)")
            state = .required(policy)
        } else {
            state = .allowed
        }
    }

    private func fetchWithTimeout() async throws -> AppUpdatePolicy? {
        try await withThrowingTaskGroup(of: AppUpdatePolicy?.self) { group in
            group.addTask { try await self.fetch() }
            group.addTask {
                try await Task.sleep(for: self.timeout)
                throw CancellationError()
            }
            defer { group.cancelAll() }
            return try await group.next() ?? nil
        }
    }
}
