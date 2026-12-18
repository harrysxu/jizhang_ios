import XCTest
import StoreKit
import StoreKitTest
@testable import jizhang

@MainActor
final class LocalStoreKitTests: XCTestCase {
    // SKTestSession 写入购买、到期和退款后，StoreKit 的当前权益异步更新。
    private func waitForStatus(
        _ manager: SubscriptionManager,
        matching expected: jizhang.SubscriptionStatus
    ) async throws {
        for _ in 0..<150 {
            await manager.refreshStatus()
            if manager.subscriptionStatus == expected { return }
            try await Task.sleep(for: .milliseconds(100))
        }
        var actual: [String] = []
        for await item in StoreKit.Transaction.currentEntitlements {
            switch item {
            case .verified(let transaction): actual.append("verified \(transaction.productID) expiry \(String(describing: transaction.expirationDate))")
            case .unverified(let transaction, _): actual.append("unverified \(transaction.productID)")
            }
        }
        XCTAssertEqual(manager.subscriptionStatus, expected, "StoreKit entitlement snapshot: \(actual)")
    }

    func testMonthlyPurchaseExpiryYearlyRestoreAndRefund() async throws {
        let session = try makeLocalStoreSession()
        defer { session.clearTransactions() }
        // Use StoreKit's accelerated clock and let a nonrenewing monthly term
        // actually elapse. Forcing expiry can leave the verified expirationDate unchanged.
        session.timeRate = .oneRenewalEveryTenSeconds
        let manager = SubscriptionManager()
        await manager.loadProducts()
        let monthly = try XCTUnwrap(manager.monthlyProduct)
        XCTAssertFalse(monthly.displayPrice.isEmpty)
        let empty = await manager.restorePurchases()
        guard case .failed = empty else { return XCTFail("空购买记录不能恢复会员") }
        let result = await manager.purchase(monthly)
        XCTAssertEqual(result, .success)
        XCTAssertTrue(manager.ledgerAccess(count: 4).canCreate)
        let transaction = try XCTUnwrap(session.allTransactions().first { $0.productIdentifier == monthly.id })
        try session.disableAutoRenewForTransaction(identifier: transaction.identifier)
        await manager.refreshStatus()
        XCTAssertTrue(manager.hasAccess(to: .comparisonReport))
        try await waitForStatus(manager, matching: .free)
        XCTAssertFalse(manager.hasAccess(to: .comparisonReport))
        XCTAssertFalse(manager.ledgerAccess(count: 4).canCreate)
        XCTAssertTrue(manager.ledgerAccess(count: 4).canExportBackup)

        let yearly = try await session.buyProduct(identifier: SubscriptionProducts.yearlyID)
        let restored = await manager.restorePurchases()
        XCTAssertEqual(restored, .success)
        XCTAssertTrue(manager.hasAccess(to: .comparisonReport))
        XCTAssertTrue(manager.ledgerAccess(count: 4).canCreate)
        try session.refundTransaction(identifier: UInt(yearly.id))
        try await waitForStatus(manager, matching: .free)
        XCTAssertFalse(manager.hasAccess(to: .comparisonReport))
    }

    func testLifetimeOutlastsSubscriptionButNotRefund() async throws {
        let session = try makeLocalStoreSession()
        defer { session.clearTransactions() }
        let manager = SubscriptionManager()
        let monthly = try await session.buyProduct(identifier: SubscriptionProducts.monthlyID)
        try await waitForStatus(manager, matching: .premium(expiresAt: monthly.expirationDate))
        let lifetime = try await session.buyProduct(identifier: SubscriptionProducts.lifetimeID)
        try await waitForStatus(manager, matching: .lifetime)
        try session.expireSubscription(productIdentifier: SubscriptionProducts.monthlyID)
        try await waitForStatus(manager, matching: .lifetime)
        try session.refundTransaction(identifier: UInt(lifetime.id))
        try await waitForStatus(manager, matching: .free)
        XCTAssertFalse(manager.hasAccess(to: .comparisonReport))
    }

    func testFailurePendingAndOfflineDoNotUnlock() async throws {
        let session = try makeLocalStoreSession()
        defer { session.clearTransactions() }
        let manager = SubscriptionManager()
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        await manager.loadProducts()
        XCTAssertTrue(manager.availableProducts.isEmpty)
        try await session.setSimulatedError(nil, forAPI: .loadProducts)
        await manager.loadProducts()
        let product = try XCTUnwrap(manager.yearlyProduct)
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        guard case .failed = await manager.purchase(product) else { return XCTFail("离线购买应提示失败") }
        XCTAssertFalse(manager.hasAccess(to: .comparisonReport))
        try await session.setSimulatedError(nil, forAPI: .purchase)
        session.askToBuyEnabled = true
        let pending = await manager.purchase(product)
        XCTAssertEqual(pending, .pending)
        XCTAssertFalse(manager.hasAccess(to: .comparisonReport))
        XCTAssertFalse(manager.isPurchasing)
    }
}
