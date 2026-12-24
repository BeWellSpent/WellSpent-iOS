import Foundation
import Testing
import WellSpentAPI
import WellSpentREST
@testable import WellSpent

@Suite("PlaidConnectionsViewModel")
@MainActor
struct PlaidConnectionsViewModelTests {
    private func makeViewModel() -> PlaidConnectionsViewModel {
        PlaidConnectionsViewModel(
            restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1")
        )
    }

    @Test("budgetName(for:) finds the matching budget's name")
    func budgetNameFindsMatch() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(budgets: [
            .with { $0.id = "budget-1"; $0.name = "Household Budget" },
            .with { $0.id = "budget-2"; $0.name = "Side Business" },
        ])

        #expect(viewModel.budgetName(for: "budget-2") == "Side Business")
    }

    @Test("budgetName(for:) falls back to a placeholder when no budget matches")
    func budgetNameFallsBackWhenNoMatch() {
        let viewModel = makeViewModel()
        viewModel.setStateForTesting(budgets: [.with { $0.id = "budget-1"; $0.name = "Household Budget" }])

        #expect(viewModel.budgetName(for: "nonexistent") == "Unknown budget")
    }

    @Test("handleLinkExit clears the active session state")
    func handleLinkExitClearsState() async {
        let viewModel = makeViewModel()
        await viewModel.startConnect(budgetProfileID: "budget-1") // will fail against the unreachable client, that's fine
        viewModel.handleLinkExit()

        #expect(viewModel.activeLinkToken == nil)
        #expect(viewModel.managingAccountsConnectionID == nil)
    }

    @Test("handleLinkSuccess with no active session is a safe no-op")
    func handleLinkSuccessNoOpWithoutSession() async {
        let viewModel = makeViewModel()
        await viewModel.handleLinkSuccess(publicToken: "public-token-sandbox")

        #expect(viewModel.activeLinkToken == nil)
        #expect(viewModel.managingAccountsConnectionID == nil)
    }
}

@Suite("PlaidConnectionsViewModel — budget scope")
@MainActor
struct PlaidConnectionsViewModelBudgetScopeTests {
    private func makeViewModel(budgetProfileID: String?) -> PlaidConnectionsViewModel {
        PlaidConnectionsViewModel(
            restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1"),
            budgetProfileID: budgetProfileID
        )
    }

    @Test("A budget-scoped list captions rows with who linked the connection")
    func budgetScopeSubtitleIsOwner() {
        let viewModel = makeViewModel(budgetProfileID: "budget-1")
        let connection = Wellspent_V1_PlaidConnection.with {
            $0.budgetProfileID = "budget-1"
            $0.ownerName = "Grace Hopper"
        }

        #expect(viewModel.subtitle(for: connection) == "Grace Hopper")
    }

    @Test("A cross-budget list captions rows with the budget they feed")
    func userScopeSubtitleIsBudget() {
        let viewModel = makeViewModel(budgetProfileID: nil)
        viewModel.setStateForTesting(budgets: [
            .with { $0.id = "budget-1"; $0.name = "Household Budget" },
        ])
        let connection = Wellspent_V1_PlaidConnection.with {
            $0.budgetProfileID = "budget-1"
            $0.ownerName = "Grace Hopper"
        }

        #expect(viewModel.subtitle(for: connection) == "Household Budget")
    }

    @Test("A budget-scoped screen hides warnings belonging to other budgets")
    func warningsFilteredToBudget() {
        let viewModel = makeViewModel(budgetProfileID: "budget-1")
        viewModel.setStateForTesting(warnings: [
            .with { $0.budgetProfileID = "budget-1"; $0.memberName = "Ada" },
            .with { $0.budgetProfileID = "budget-2"; $0.memberName = "Grace" },
        ])

        #expect(viewModel.visibleWarnings.count == 1)
        #expect(viewModel.visibleWarnings.first?.memberName == "Ada")
    }

    @Test("A cross-budget screen shows every warning")
    func warningsUnfilteredWithoutScope() {
        let viewModel = makeViewModel(budgetProfileID: nil)
        viewModel.setStateForTesting(warnings: [
            .with { $0.budgetProfileID = "budget-1" },
            .with { $0.budgetProfileID = "budget-2" },
        ])

        #expect(viewModel.visibleWarnings.count == 2)
    }

    // MARK: inactivity (#141)

    private func budgetScoped() -> PlaidConnectionsViewModel {
        PlaidConnectionsViewModel(restClient: RESTClient.makePublicClient(baseURL: "http://localhost:1"), budgetProfileID: "budget-1")
    }

    @Test("a paused link names its owner and when they were last here")
    func pausedCaption() {
        let viewModel = budgetScoped()
        let since = Date(timeIntervalSince1970: 1_793_000_000)
        let link = Wellspent_V1_PlaidConnection.with { $0.id = "c1"; $0.ownerName = "Sam"; $0.status = "active" }
        viewModel.setStateForTesting(connections: [link], inactivity: ["c1": .init(paused: true, inactiveSince: since)])

        #expect(viewModel.isPausedForInactivity(link))
        #expect(!viewModel.isDisconnectedForInactivity(link))
        #expect(viewModel.inactivityCaption(for: link) == PlaidInactivityText.paused(owner: "Sam", since: since))
        #expect(viewModel.inactivityCaption(for: link)?.hasPrefix("Sam") == true)
    }

    @Test("a link disconnected for inactivity says when, and is not paused")
    func disconnectedCaption() {
        let viewModel = budgetScoped()
        let at = Date(timeIntervalSince1970: 1_796_000_000)
        let link = Wellspent_V1_PlaidConnection.with { $0.id = "c2"; $0.ownerName = "Me"; $0.status = "disconnected"; $0.isOwner = true }
        viewModel.setStateForTesting(connections: [link], inactivity: ["c2": .init(disconnectedForInactivity: true, disconnectedAt: at)])

        #expect(viewModel.isDisconnectedForInactivity(link))
        #expect(!viewModel.isPausedForInactivity(link))
        #expect(viewModel.inactivityCaption(for: link) == PlaidInactivityText.disconnected(at: at))
    }

    @Test("an ordinary link has no inactivity caption")
    func ordinaryLink() {
        let viewModel = budgetScoped()
        let link = Wellspent_V1_PlaidConnection.with { $0.id = "c3"; $0.status = "active" }
        viewModel.setStateForTesting(connections: [link], inactivity: ["c3": .init()])

        #expect(viewModel.inactivityCaption(for: link) == nil)
        #expect(!viewModel.isPausedForInactivity(link))
    }

    private func link(_ id: String, bank: String = "Chase", owner: String = "Me", isOwner: Bool = true, status: String = "active") -> Wellspent_V1_PlaidConnection {
        .with { $0.id = id; $0.institutionName = bank; $0.ownerName = owner; $0.isOwner = isOwner; $0.status = status }
    }

    @Test("only the caller's own live links can be extended")
    func extendableConnections() {
        let viewModel = budgetScoped()
        viewModel.setStateForTesting(
            connections: [link("mine"), link("theirs", isOwner: false), link("gone", status: "disconnected"), link("idle")],
            inactivity: ["idle": .init(disconnectedForInactivity: true, disconnectedAt: Date())]
        )

        #expect(viewModel.extendableConnections.map(\.id) == ["mine"])
    }

    @Test("with no link of their own the caller goes straight to Link")
    func noExtendableConnections() {
        let viewModel = budgetScoped()
        viewModel.setStateForTesting(connections: [link("theirs", isOwner: false)])

        #expect(viewModel.extendableConnections.isEmpty)
    }

    @Test("two links carrying the same account are each flagged and name it")
    func duplicateIsFlaggedOnBothRows() {
        let viewModel = budgetScoped()
        let mine = link("a"), theirs = link("b", owner: "Sam", isOwner: false)
        let shared = PlaidRESTMapping.Details.Account(id: "p1", name: "Premier Checking ···4821")
        viewModel.setStateForTesting(connections: [mine, theirs], details: [
            "a": .init(accounts: [shared], sharesAccountsWith: ["b"]),
            "b": .init(accounts: [.init(id: "p2", name: " premier checking ···4821")], sharesAccountsWith: ["a"]),
        ])

        #expect(viewModel.isDuplicate(mine))
        #expect(viewModel.duplicateNote(for: mine)?.contains("Premier Checking ···4821") == true)
        #expect(viewModel.duplicateNote(for: mine)?.contains("Sam") == true)
        #expect(viewModel.isDuplicate(theirs))
    }

    @Test("links with different accounts, or no shared ids, are not duplicates")
    func notDuplicate() {
        let viewModel = budgetScoped()
        let a = link("a"), b = link("b", owner: "Sam", isOwner: false)
        viewModel.setStateForTesting(connections: [a, b], details: [
            "a": .init(accounts: [.init(id: "p1", name: "Checking ···1111")], sharesAccountsWith: []),
            "b": .init(accounts: [.init(id: "p2", name: "Checking ···2222")], sharesAccountsWith: ["a"]),
        ])

        #expect(!viewModel.isDuplicate(a))
        #expect(!viewModel.isDuplicate(b))
    }

    @Test("accounts and history start come from the details, empty when the server sent none")
    func accountsAndHistory() {
        let viewModel = budgetScoped()
        let a = link("a"), b = link("b")
        let from = Date(timeIntervalSince1970: 1_780_000_000)
        viewModel.setStateForTesting(connections: [a, b], details: ["a": .init(accounts: [.init(id: "p1", name: "Savings ···9")], historyFrom: from)])

        #expect(viewModel.accounts(for: a).map(\.name) == ["Savings ···9"])
        #expect(viewModel.historyFrom(a) == from)
        #expect(viewModel.accounts(for: b).isEmpty)
        #expect(viewModel.historyFrom(b) == nil)
    }
}
