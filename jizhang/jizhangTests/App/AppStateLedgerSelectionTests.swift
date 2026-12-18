import XCTest
import SwiftData
@testable import jizhang

@MainActor
final class AppStateLedgerSelectionTests: XCTestCase {
    func testMemoryLaunchDoesNotReplaceSharedSelection() throws {
        let shared = try XCTUnwrap(UserDefaults(suiteName: AppConstants.appGroupIdentifier))
        let before = shared.string(forKey: "currentLedgerId")
        let beforeSummary = shared.string(forKey: "lastSeenUpdateSummaryVersion")
        let memory = AppState(environment: .automatic())
        XCTAssertEqual(memory.environment.storeMode, .inMemory)
        XCTAssertNil(memory.environment.launchDefaults)
        memory.dismissUpdateSummary()
        let other = Ledger(name: "QA-private")
        memory.currentLedger = other
        XCTAssertTrue(shared.string(forKey: "currentLedgerId") == before, "内存测试覆盖了共享账本选择")
        XCTAssertTrue(shared.string(forKey: "lastSeenUpdateSummaryVersion") == beforeSummary)
    }

    func testRestoresLastSelectedLedgerBeforeDefaultLedger() throws {
        let fixture = try makeFixture()
        withSavedLedgerID(fixture.selected.id) { defaults in
            let state = AppState(environment: makeEnvironment(container: fixture.container, defaults: defaults))

            XCTAssertEqual(state.currentLedger?.id, fixture.selected.id)
            XCTAssertEqual(state.launchState, .ready)
        }
    }

    func testFallsBackToDefaultWhenLastSelectedLedgerIsArchived() throws {
        let fixture = try makeFixture()
        fixture.selected.isArchived = true
        try fixture.container.mainContext.save()

        withSavedLedgerID(fixture.selected.id) { defaults in
            let state = AppState(environment: makeEnvironment(container: fixture.container, defaults: defaults))

            XCTAssertEqual(state.currentLedger?.id, fixture.defaultLedger.id)
            XCTAssertEqual(defaults.string(forKey: "currentLedgerId"), fixture.defaultLedger.id.uuidString)
            XCTAssertEqual(state.launchState, .ready)
        }
    }

    func testAllArchivedOverQuotaStoreCanReopenExistingLedgerWithoutCreatingOne() throws {
        let fixture = try makeFixture()
        let context = fixture.container.mainContext
        fixture.defaultLedger.isArchived = true
        fixture.selected.isArchived = true
        for name in ["家庭", "旅行"] {
            let archived = Ledger(name: name)
            archived.isArchived = true
            context.insert(archived)
        }
        try context.save()

        try withSavedLedgerID(fixture.selected.id) { defaults in
            let state = AppState(environment: makeEnvironment(container: fixture.container, defaults: defaults))
            XCTAssertNil(state.currentLedger)
            XCTAssertEqual(state.launchState, .ready)
            XCTAssertFalse(state.subscriptionManager.ledgerAccess(count: 4).canCreate)
            try LedgerViewModel(modelContext: context).unarchiveLedger(fixture.selected)
            state.validateCurrentLedger()
            XCTAssertEqual(state.currentLedger?.id, fixture.selected.id)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<Ledger>()), 4)
            XCTAssertTrue(fixture.defaultLedger.isArchived)
        }
    }

    private func makeFixture() throws -> (
        container: ModelContainer,
        defaultLedger: Ledger,
        selected: Ledger
    ) {
        let configuration = ModelConfiguration(
            schema: ModelContainerFactory.schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: ModelContainerFactory.schema,
            configurations: [configuration]
        )
        let defaultLedger = Ledger(name: "默认账本", sortOrder: 0, isDefault: true)
        let selected = Ledger(name: "上次使用账本", sortOrder: 1)
        container.mainContext.insert(defaultLedger)
        container.mainContext.insert(selected)
        try container.mainContext.save()
        return (container, defaultLedger, selected)
    }

    private func makeEnvironment(container: ModelContainer, defaults: UserDefaults) -> AppEnvironment {
        AppEnvironment(
            containerFactory: ExistingStoreFactory(container: container),
            storeMode: .inMemory,
            launchDefaults: defaults,
            cloudKitService: CloudKitService(container: nil, startMonitoring: false),
            subscriptionManager: SubscriptionManager(startStoreKit: false),
            recoveryPackageService: RecoveryPackageService(),
            now: Date.init,
            reloadWidgets: {}
        )
    }

    private func withSavedLedgerID(_ id: UUID, operation: (UserDefaults) throws -> Void) rethrows {
        let domain = "LedgerSelectionTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: domain)!
        defer { defaults.removePersistentDomain(forName: domain) }
        defaults.set(id.uuidString, forKey: "currentLedgerId")
        try operation(defaults)
    }
}

private struct ExistingStoreFactory: ModelContainerProviding {
    let container: ModelContainer

    @MainActor
    func makeContainer(mode: StoreMode) throws -> StoreBootstrapResult {
        StoreBootstrapResult(
            container: container,
            storeURL: nil,
            isNewStore: false,
            usesCloudKit: false
        )
    }
}
