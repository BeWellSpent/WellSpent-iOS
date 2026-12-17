import Foundation

/// The minimum build the server will let run, and where to get a newer one.
nonisolated struct AppUpdatePolicy: Codable, Equatable {
    let minimumBuild: Int
    let updateURL: String

    /// True when the running build is older than the minimum. An unreadable
    /// build never blocks: a bad Info.plist must not lock everyone out.
    func blocks(build: Int?) -> Bool {
        guard let build else { return false }
        return build < minimumBuild
    }

    /// The running `CFBundleVersion` (`CURRENT_PROJECT_VERSION`) as a number.
    static var currentBuild: Int? {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String).flatMap(Int.init)
    }
}

/// Last policy the server returned, so a block still holds when offline.
nonisolated struct AppUpdatePolicyStore {
    private let defaults: UserDefaults
    private static let key = "appUpdatePolicy"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> AppUpdatePolicy? {
        defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(AppUpdatePolicy.self, from: $0) }
    }

    func save(_ policy: AppUpdatePolicy?) {
        defaults.set(policy.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.key)
    }
}
