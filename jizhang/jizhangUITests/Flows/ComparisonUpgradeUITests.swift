import XCTest
import StoreKitTest

@MainActor
final class ComparisonUpgradeUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(withExpense: Bool = false) {
        app.launchArguments = ["--uitesting", "--reset", "--existing-user", "--skip-update-summary", "--storekit-testing"]
        app.launch()
        XCTAssertTrue(app.buttons[uiText("洞察", "Insights")].waitForExistence(timeout: 12))
        if withExpense {
            UITestHelpers(app: app).addExpense(amount: "36", category: "餐饮")
        }
        app.buttons[uiText("洞察", "Insights")].tap()
        XCTAssertTrue(app.buttons[uiText("对比", "Comparison")].waitForExistence(timeout: 6))
        app.buttons[uiText("按年", "By Year")].tap()
        app.buttons[uiText("对比", "Comparison")].tap()
        XCTAssertTrue(app.staticTexts["comparison.example.saving"].waitForExistence(timeout: 6))
        XCTAssertEqual(app.staticTexts["comparison.example"].label, uiText("示例数据 · 高级版", "Sample Data · Premium"))
        let sample = Decimal(240).formatted(.currency(code: "CNY"))
        XCTAssertTrue(app.staticTexts["comparison.example.saving"].label.contains(sample))
        XCTAssertTrue(app.buttons[uiText("恢复购买", "Restore Purchases")].exists)
        XCTAssertFalse(app.staticTexts[uiText("功能对比", "Compare Plans")].exists)
    }

    private func assertMonthlyCheckoutPrice() {
        let monthly = app.buttons["subscription.com.xxl.jizhang.subscription.monthly"]
        let checkout = app.buttons["subscription.purchase"]
        let parts = checkout.label.components(separatedBy: " · ")
        XCTAssertEqual(parts.first, uiText("立即订阅", "Subscribe"))
        XCTAssertEqual(parts.count, 2)
        guard let price = parts.last, parts.count == 2 else { return }
        XCTAssertTrue(price.contains(where: { $0.isNumber }))
        XCTAssertTrue(monthly.label.contains(price))
    }

    private func selectMonthly() {
        let monthly = app.buttons["subscription.com.xxl.jizhang.subscription.monthly"]
        XCTAssertTrue(monthly.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["subscription.purchase"].isEnabled)
        monthly.tap()
        XCTAssertTrue(app.buttons["subscription.purchase"].isEnabled)
        assertMonthlyCheckoutPrice()
        capture("comparison-offer")
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testAccessibleOfferKeepsAmountsAndActionsReachable() throws {
        let session = try makeLocalStoreSession()
        session.disableDialogs = false
        defer { session.clearTransactions() }
        app.launchArguments = ["--uitesting", "--reset", "--existing-user", "--skip-update-summary",
                               "--storekit-testing", "-UIPreferredContentSizeCategoryName",
                               "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let insights = app.buttons[uiText("洞察", "Insights")]
        XCTAssertTrue(insights.waitForExistence(timeout: 12))
        XCTAssertGreaterThanOrEqual(insights.frame.height, 44)
        insights.tap()
        let comparison = app.buttons[uiText("对比", "Comparison")]
        XCTAssertTrue(comparison.waitForExistence(timeout: 6))
        comparison.tap()
        let close = app.buttons[uiText("关闭", "Close")]
        let title = app.staticTexts[uiText("月度对比", "Monthly Comparison")].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 6))
        XCTAssertTrue(title.exists)
        XCTAssertFalse(title.frame.intersects(close.frame))
        let saving = app.staticTexts["comparison.example.saving"]
        XCTAssertTrue(saving.label.contains(Decimal(240).formatted(.currency(code: "CNY"))))
        let sampleAmounts = [1200, 960].map { amount in
            let text = Decimal(amount).formatted(.currency(code: "CNY"))
            return app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        }
        for amount in sampleAmounts { XCTAssertTrue(amount.exists) }
        capture("comparison-accessibility")
        // Keep both values visible together in the attachment, even with the tall header.
        func scrollOffer(by fraction: CGFloat) {
            // Drag from the ScrollView padding, outside every product and checkout control.
            let edge = 8 / app.frame.width
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: edge, dy: 0.87))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: edge, dy: 0.87 - fraction))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .default, thenHoldForDuration: 0.3)
        }
        // Scroll only when the longer example pushes a month below the screen.
        if sampleAmounts.contains(where: { $0.frame.isEmpty || $0.frame.maxY > app.frame.maxY - 24 }) {
            let offset = (saving.frame.maxY - title.frame.maxY) / app.frame.height
            scrollOffer(by: min(0.48, max(0.1, offset - 0.15)))
        }
        for amount in sampleAmounts {
            XCTAssertFalse(amount.frame.isEmpty)
            XCTAssertGreaterThanOrEqual(amount.frame.minY, title.frame.maxY)
            XCTAssertLessThanOrEqual(amount.frame.maxY, app.frame.maxY)
        }
        capture("comparison-amounts")
        let monthly = app.buttons["subscription.com.xxl.jizhang.subscription.monthly"]
        XCTAssertTrue(monthly.waitForExistence(timeout: 10))
        for _ in 0..<5 where !monthly.isHittable { scrollOffer(by: 0.35) }
        XCTAssertTrue(monthly.isHittable)
        let purchase = app.buttons["subscription.purchase"]
        XCTAssertFalse(purchase.isEnabled)
        monthly.tap()
        XCTAssertTrue(monthly.isSelected)
        let restore = app.buttons[uiText("恢复购买", "Restore Purchases")]
        for _ in 0..<8 where !restore.isHittable || restore.frame.maxY > app.frame.maxY - 24 {
            scrollOffer(by: 0.3)
        }
        XCTAssertTrue(restore.isHittable)
        XCTAssertTrue(monthly.isSelected)
        XCTAssertTrue(session.allTransactions().isEmpty)
        XCTAssertTrue(purchase.isHittable)
        XCTAssertTrue(purchase.isEnabled)
        XCTAssertTrue(close.isHittable)
        assertMonthlyCheckoutPrice()
        capture("comparison-actions")
        close.tap()
        XCTAssertTrue(saving.waitForNonExistence(timeout: 6))
        XCTAssertTrue(session.allTransactions().isEmpty)
    }

    func testBuyReturnsToMonthlyComparison() throws {
        let session = try makeLocalStoreSession()
        defer { session.clearTransactions() }
        launch(withExpense: true)
        selectMonthly()
        app.buttons["subscription.purchase"].tap()
        XCTAssertTrue(app.buttons[uiText("月度对比", "Monthly Comparison")].waitForExistence(timeout: 12))
        XCTAssertTrue(app.buttons[uiText("对比", "Comparison")].isSelected)
        XCTAssertTrue(app.buttons[uiText("按月", "By Month")].isSelected)
        XCTAssertTrue(app.buttons[uiText("月度对比", "Monthly Comparison")].isSelected)
        let actual = app.staticTexts["comparison.currentAmount"].firstMatch
        XCTAssertTrue(actual.waitForExistence(timeout: 6))
        XCTAssertEqual(actual.label, Decimal(36).formatted(.currency(code: "CNY")))
        XCTAssertEqual(app.staticTexts["comparison.difference"].label, "+" + actual.label)
        XCTAssertTrue(app.staticTexts[uiText("新增", "New")].firstMatch.exists)
        XCTAssertFalse(app.staticTexts["100.0%"].exists)
        XCTAssertFalse(app.staticTexts["comparison.example.saving"].exists)
        capture("comparison-unlocked")
    }

    // SpringBoard exposes the button before the StoreKit sheet finishes sliding in.
    private func waitForStableDismissButton(_ button: XCUIElement) async throws {
        var previous: CGRect?
        var stableSamples = 0
        for _ in 0..<16 {
            if button.exists, button.isHittable {
                let frame = button.frame
                stableSamples = frame == previous && !frame.isEmpty ? stableSamples + 1 : 0
                if stableSamples == 2 { return }
                previous = frame
            } else {
                previous = nil
                stableSamples = 0
            }
            try await Task.sleep(for: .milliseconds(250))
        }
        XCTFail("StoreKit confirmation did not settle")
    }

    func testSystemCancellationLeavesAnnualOverview() async throws {
        let session = try makeLocalStoreSession()
        session.disableDialogs = false
        defer { session.clearTransactions() }
        launch()
        selectMonthly()
        app.buttons["subscription.purchase"].tap()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let cancel = system.navigationBars["Xcode"].buttons["dismiss"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 12))
        try await waitForStableDismissButton(cancel)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "comparison-confirmation"
        shot.lifetime = .keepAlways
        add(shot)
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 6), "StoreKit confirmation is still visible")
        XCTAssertTrue(app.staticTexts["comparison.example.saving"].waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons[uiText("总览", "Overview")].isSelected)
        XCTAssertTrue(app.buttons[uiText("按年", "By Year")].isSelected)
        XCTAssertTrue(session.allTransactions().isEmpty)
        capture("comparison-cancelled")
    }

    func testDismissPreservesOverviewAndTrendKeepsStandardUpgrade() throws {
        let session = try makeLocalStoreSession()
        defer { session.clearTransactions() }
        launch()
        app.buttons[uiText("关闭", "Close")].tap()
        XCTAssertTrue(app.buttons[uiText("总览", "Overview")].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons[uiText("总览", "Overview")].isSelected)
        XCTAssertTrue(app.buttons[uiText("按年", "By Year")].isSelected)
        capture("comparison-dismissed")
        app.buttons[uiText("趋势", "Trend")].tap()
        XCTAssertTrue(app.staticTexts[uiText("升级高级版", "Upgrade to Premium")].waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts["comparison.example.saving"].exists)
    }

    func testEmptyRestoreAndExternalPurchaseWhileViewingOffer() async throws {
        let session = try makeLocalStoreSession()
        defer { session.clearTransactions() }
        launch()
        let restore = app.buttons[uiText("恢复购买", "Restore Purchases")]
        restore.tap()
        let message = app.alerts.firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 10))
        XCTAssertTrue(message.staticTexts[uiText("没有找到可恢复的有效购买。", "No eligible purchases were found to restore.")].exists)
        message.buttons[uiText("确定", "Confirm")].tap()
        XCTAssertTrue(restore.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons[uiText("月度对比", "Monthly Comparison")].exists)
        _ = try await session.buyProduct(identifier: "com.xxl.jizhang.subscription.yearly")
        XCTAssertTrue(app.buttons[uiText("月度对比", "Monthly Comparison")].waitForExistence(timeout: 12))
        XCTAssertTrue(app.buttons[uiText("按月", "By Month")].isSelected)
        XCTAssertTrue(app.buttons[uiText("对比", "Comparison")].isSelected)
    }
}
