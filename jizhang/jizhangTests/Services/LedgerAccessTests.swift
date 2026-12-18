import XCTest
import SwiftData
@testable import jizhang

@MainActor
final class LedgerAccessTests: XCTestCase {
    private func create(_ name: String, in context: ModelContext, using manager: SubscriptionManager) throws {
        try LedgerViewModel(modelContext: context).createLedger(
            name: name, colorHex: "#007AFF", iconName: "book.fill", subscriptionManager: manager
        )
    }

    func testFreeQuotaCountsDefaultAndArchivesAndOnlyBlocksCreation() throws {
        let container = try TestHelpers.createInMemoryContainer()
        let context = container.mainContext
        let manager = SubscriptionManager(startStoreKit: false)
        let model = LedgerViewModel(modelContext: context)
        let first = try DataInitializer(modelContext: context).initializeDefaultData()
        first.isDefault = true
        try context.save()
        XCTAssertTrue(manager.ledgerAccess(count: 1).canCreate)
        XCTAssertFalse(manager.hasAccess(to: .accountManagement))
        try create("家庭", in: context, using: manager)
        try model.archiveLedger(first)
        try create("旅行", in: context, using: manager)
        let accounts = try context.fetchCount(FetchDescriptor<Account>())
        let categories = try context.fetchCount(FetchDescriptor<jizhang.Category>())
        XCTAssertFalse(manager.ledgerAccess(count: 3).canCreate)
        XCTAssertFalse(manager.ledgerAccess(count: 3).canExportBackup)
        XCTAssertThrowsError(try create("第 4 本", in: context, using: manager)) {
            guard case LedgerError.freeLimitReached = $0 else { return XCTFail("\($0)") }
        }
        try model.unarchiveLedger(first)
        try model.updateLedger(first, name: "个人", currencyCode: "CNY", colorHex: "#007AFF", iconName: "book.fill")
        XCTAssertEqual(first.name, "个人")
        XCTAssertFalse(first.isArchived)
        XCTAssertThrowsError(try model.deleteLedger(first, subscriptionManager: manager))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Ledger>()), 3)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Account>()), accounts)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<jizhang.Category>()), categories)
    }

    func testCannotRemoveOnlyActiveLedger() throws {
        let container = try TestHelpers.createInMemoryContainer()
        let context = container.mainContext
        let manager = SubscriptionManager(startStoreKit: false, initialStatus: .lifetime)
        try create("A", in: context, using: manager)
        let model = LedgerViewModel(modelContext: context)
        let first = try XCTUnwrap(context.fetch(FetchDescriptor<Ledger>()).first)
        XCTAssertTrue(first.isDefault)
        XCTAssertThrowsError(try model.archiveLedger(first))
        XCTAssertThrowsError(try model.deleteLedger(first, subscriptionManager: manager))
        XCTAssertFalse(first.isArchived)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Ledger>()), 1)
    }

    func testOverQuotaSurvivesReopenExpiryBackupAndRestoredAccess() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // SQLite 可能异步关闭，唯一测试库随沙盒临时目录回收。
        let mode = StoreMode.uiTest(dir.appendingPathComponent("old.sqlite"), reset: false)
        let factory = ModelContainerFactory()
        let monthly = SubscriptionManager(startStoreKit: false, initialStatus: .premium(expiresAt: .distantFuture))
        let ids: Set<UUID>
        let transactionID: UUID
        do {
            let store = try factory.makeContainer(mode: mode)
            let context = store.container.mainContext
            for i in 1...5 { try create("模拟\(i)", in: context, using: monthly) }
            let ledgers = try context.fetch(FetchDescriptor<Ledger>(sortBy: [SortDescriptor(\.sortOrder)]))
            ids = Set(ledgers.map(\.id))
            let last = try XCTUnwrap(ledgers.last)
            let account = try XCTUnwrap(last.accounts?.first)
            account.balance = 987
            let category = try XCTUnwrap(last.categories?.first { $0.type == .expense })
            let record = Transaction(ledger: last, amount: 13, type: .expense, fromAccount: account, category: category)
            transactionID = record.id
            context.insert(record)
            try context.save()
        }

        let reopened = try factory.makeContainer(mode: mode)
        XCTAssertFalse(reopened.isNewStore)
        let context = reopened.container.mainContext
        let expired = SubscriptionManager(startStoreKit: false, initialStatus: .premium(expiresAt: .distantPast))
        XCTAssertThrowsError(try create("到期后", in: context, using: expired))
        let existing = try context.fetch(FetchDescriptor<Ledger>())
        XCTAssertEqual(Set(existing.map(\.id)), ids)
        XCTAssertTrue(expired.ledgerAccess(count: existing.count).canExportBackup)
        XCTAssertFalse(expired.hasAccess(to: .exportData))
        XCTAssertFalse(expired.hasAccess(to: .importLedger))
        let last = try XCTUnwrap(existing.first { $0.name == "模拟5" })
        XCTAssertEqual(last.transactions?.first?.id, transactionID)
        XCTAssertEqual(last.transactions?.first?.fromAccount?.balance, 987)
        XCTAssertEqual(last.transactions?.first?.amount, 13)
        let data = try LedgerExportService().export(ledger: last)
        XCTAssertEqual(try LedgerImportService(modelContext: context).preview(from: data).transactionCount, 1)
        let restored = SubscriptionManager(startStoreKit: false, initialStatus: .lifetime)
        try create("恢复后", in: context, using: restored)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Ledger>()), 6)
        XCTAssertEqual(last.transactions?.first?.id, transactionID)
    }
}
