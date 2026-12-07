# C# cutover follow-ups

Moved verbatim from `CLAUDE.md` so it loads only when needed. Read it when working in this area.

## Orphaned endpoint missed by the C# cutover — `ListCountries` (issue #87 follow-up)

Reported live: after the Go backend's Cloud Run service was deleted, the app failed to open
past launch with a 404 on some accounts. Root cause: `ListCountries` was never one of the 7
domains tracked through the C2 cutover (it's conceptually part of the original 3
global-and-cacheable REST endpoints — status banner, countries, changelog — but the cutover
work only ever named "Status+Changelog"), so its one call site in each of 3 files
(`ProfileCompletionGateViewModel.loadCountries`, `RegisterViewModel.loadCountries`,
`SettingsViewModel.load`) kept calling `enabledCountries()` on a REST client built from
`session.publicRESTClient` (the Go base URL) regardless of any feature flag — the only
unflagged Go REST call site left in the app once every other endpoint had been migrated.
Every other call site's `restClient`/`publicRESTClient` parameter had already been repointed
at `session.csharpPublicRESTClient`; these three were the one place a caller still passed the
Go client in. `ProfileCompletionGateView` is especially exposed: it's constructed
unconditionally in `RootView`'s launch `.task` for every authenticated session and replaces
the whole app outright while its gate is open, so an account with no country set (any
Google/Apple sign-up, pending the "one more thing" screen) hit this on every single launch.
Fixed by changing what's passed at the three call sites (`RootView.swift`, `LoginView.swift`,
`BudgetMenuSheet.swift`) from `session.publicRESTClient` to `session.csharpPublicRESTClient` —
no internal changes to any of the three view models were needed, since the parameter was
already just "whichever REST client to use." Confirmed via a full grep sweep that no other
call site anywhere in the app still references `session.publicRESTClient`/
`session.authenticatedRESTClient`/`session.publicClient`/`session.authenticatedClient`
outside of flag-guarded branches that are permanently dead code (every `FeatureFlags.csharp*`
flag is `YES` on both configs) — this was the only live gap. `CURRENT_PROJECT_VERSION` bumped
42 → 43.

**Correction, same day: that grep sweep had a real blind spot and missed a second, more severe
gap.** Reported live: login succeeded but the budget list never loaded, with **no
corresponding request at all** in the C# backend's own logs — the tell that the call wasn't
reaching it, not that it was reaching it and failing. Root cause: `BudgetHomeViewModel.load()`
called `budgetClient.listBudgetProfiles(...)` — the raw Connect client, pointed at the deleted
Go backend — **unconditionally**, with no `FeatureFlags.csharpBudgetEnabled` check at all. This
is the home screen's own entry point, so it broke every single launch past login. The earlier
sweep's grep pattern (`session.publicClient`/`session.authenticatedClient`) missed it because
this file never reads those properties by name — it receives an already-dereferenced
`ProtocolClient` as an `authenticatedClient` init parameter instead, same as most Budget-domain
view models. A second, app-wide sweep for *any* file with a Connect-style RPC call and zero
`FeatureFlags.csharp*` mentions anywhere in it (not just a literal `session.*Client` reference)
found exactly one hit: this file. Every other Budget-domain view model already had the correct
flag-gated dual path. Fixed by extracting the fetch into a private `fetchProfiles()` matching
the shape every other Budget call site already uses (see `BudgetDetailViewModel.fetchPeriods()`
for the reference), REST when the flag is on, Connect fallback otherwise — and logging both the
unexpected-output and Connect-failure branches, which the original code did for neither.
`CURRENT_PROJECT_VERSION` bumped 43 → 44.

## Go/ConnectRPC client fully removed (issue #87 follow-up)

The two orphaned-Connect-call bugs above (`ListCountries`, then `BudgetHomeViewModel.load()`)
were both the same root cause in different files: the Connect client was left wired in,
unflagged, as the silent fallback path, pointed at a Go backend that no longer exists. Per the
user's explicit "let's be safe and remove the go classes and everything go related from iOS" —
scoped to *client/transport* code only, keeping the generated `Wellspent_V1_*` message types as
the app's domain model (see the follow-up note below for why those stay for now).

**Removed:**
- `Packages/WellSpentAPI/Sources/WellSpentAPI/Client/{APIClient,AuthInterceptor,TokenProvider}.swift`
  and their test coverage (`AuthInterceptorTests.swift`) — the hand-written Connect wrapper.
- The `connectrpc/swift` buf plugin from `buf.gen.yaml` (the `apple/swift` plugin, message types
  only, stays) and every stale `*.connect.swift` file it had generated — `buf generate` does not
  delete outputs from a plugin once removed; those had to be `rm`'d by hand.
- The `connect-swift` SPM dependency, end to end: `Packages/WellSpentAPI/Package.swift`, and
  every trace from `WellSpent.xcodeproj/project.pbxproj` (the `XCRemoteSwiftPackageReference`,
  both `XCSwiftPackageProductDependency "Connect"` entries — app target and test target each had
  their own — the matching `PBXBuildFile`/Frameworks-phase/`packageProductDependencies` rows, and
  the `packageReferences` entry). Hand-edited since there's no CLI for a targeted dependency
  removal; verified after with `plutil -lint` and a brace-balance check before trusting it.
- Every dual-path `if FeatureFlags.csharp*Enabled { <REST> } <Connect fallback>` branch across
  the Budget domain, Auth, Plaid, and Settings — down to just the REST body, unflagged. All 7
  `FeatureFlags.csharp*Enabled` flags and `SessionStore`'s `csharpPublicRESTClient`/
  `csharpAuthenticatedRESTClient` naming are gone with them — there is exactly one REST transport
  now, so `SessionStore.publicRESTClient`/`.authenticatedRESTClient` is it, unconditionally.

**A third orphaned-Connect-call bug was caught mid-sweep, not reported live**:
`BudgetSetupViewModel.addPerson()` called `client.addBudgetPeople(request:)` unconditionally,
with no flag check and no REST branch at all, unlike every other method in that file. Fixed
before it could reach a user — the pattern (grep every file for `FeatureFlags.csharp` mentions,
flag any zero-hit file that still makes a network call) is the reusable diagnostic going
forward for this exact bug shape, not just a one-off fix.

**Follow-up, explicitly requested and not yet started**: replace `Wellspent_V1_*` protobuf
message types — still the app's domain model everywhere, used far beyond the deleted RPC calls
(every view/view model's properties, every `#Preview`, every test fixture) — with the
OpenAPI-generated `Components.Schemas.*` types the REST transport already produces natively.
Today every REST response is hand-mapped into a `Wellspent_V1_*` message
(`BudgetRESTMapping.swift`, `UserRESTMapping.swift`, `NotificationRESTMapping.swift`,
`InviteRESTMapping.swift`, `PlaidRESTMapping.swift` — one file per domain) specifically so the
rest of the app doesn't have to change; that mapping layer is the tell that the domain model and
the wire format have drifted apart; the tracked `SwiftProtobuf` dependency only exists for the
message types now, with no RPC client left to justify it. This is a second, separate,
not-yet-scoped pass — swapping the domain model is a much larger blast radius than removing a
transport (it touches every file in the app, not just network call sites) and deserves its own
plan before it starts.
