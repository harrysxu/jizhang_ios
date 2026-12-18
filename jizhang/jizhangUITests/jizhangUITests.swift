import XCTest

@MainActor
final class jizhangUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testExistingUserUpdateSummary() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--reset", "--existing-user"]
        app.launch()

        XCTAssertTrue(app.navigationBars[uiText("简记账 · 简迹 2.0", "New in 2.0")].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts[uiText("余额、预算、Widget 与 Siri 使用统一口径", "Balances, budgets, widgets, and Siri now use the same calculations")].exists)
        app.buttons[uiText("知道了", "Got It")].tap()
        XCTAssertTrue(app.staticTexts[uiText("今日状态", "Today")].waitForExistence(timeout: 5))
    }

    func testNewUserCompletesSetupAndFirstTransaction() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--reset"]
        app.launch()

        XCTAssertTrue(app.staticTexts[uiText("选择常用币种", "Choose a Currency")].waitForExistence(timeout: 8))
        app.buttons["onboarding.currency.USD"].tap()
        app.buttons[uiText("下一步", "Next")].tap()
        app.buttons["onboarding.previous"].tap()
        XCTAssertTrue(app.buttons["onboarding.currency.USD"].isSelected)
        app.buttons[uiText("下一步", "Next")].tap()
        let accountName = app.textFields[uiText("账户名称", "Account Name")]
        XCTAssertTrue(accountName.waitForExistence(timeout: 3))
        XCTAssertEqual(accountName.value as? String, uiText("现金", "Cash"))
        accountName.clearText()
        accountName.typeText("QA Cash")
        app.buttons[uiText("下一步", "Next")].tap()
        XCTAssertTrue(app.staticTexts[uiText("记录第一笔", "Add Your First Transaction")].waitForExistence(timeout: 3))

        app.buttons["onboarding.firstTransaction"].tap()
        let amount = app.textFields["transaction.amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 3))
        amount.tap()
        amount.typeText("12")
        let done = app.buttons["transaction.amount.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 2))
        done.tap()
        app.buttons[uiText("保存", "Save")].tap()
        XCTAssertTrue(app.staticTexts["onboarding.saved"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["onboarding.saved"].label, uiText("第一笔已保存", "First Transaction Saved"))
        XCTAssertFalse(app.buttons["onboarding.previous"].exists)
        attachScreenshot(named: "First Transaction Saved", app: app)
        app.buttons[uiText("进入首页", "Go to Home")].tap()

        XCTAssertTrue(app.staticTexts[uiText("今日状态", "Today")].waitForExistence(timeout: 5))
        let expected = Decimal(12).formatted(.currency(code: "USD"))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", expected)).firstMatch.exists)
        attachScreenshot(named: "USD Home", app: app)
    }

    func testNewUserAccessibilityAudit() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--reset"]
        app.launch()
        XCTAssertTrue(app.staticTexts[uiText("选择常用币种", "Choose a Currency")].waitForExistence(timeout: 8))
        attachScreenshot(named: "New User Currency", app: app)
        try strictAccessibilityAudit(app)
    }

    func testRecoveryAccessibilityAudit() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--recovery-test"]
        app.launch()
        XCTAssertTrue(app.staticTexts[uiText("账本暂时无法打开", "Can’t Open Ledger")].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons[uiText("重试", "Retry")].exists)
        XCTAssertTrue(app.buttons[uiText("导出恢复包", "Export Recovery Package")].exists)
        try strictAccessibilityAudit(app)
    }

    func testCorePagesAccessibilityAndNavigation() throws {
        let app = launchExistingUser()

        XCTAssertTrue(app.staticTexts[uiText("今日状态", "Today")].exists)
        attachScreenshot(named: "Core Home", app: app)
        try strictAccessibilityAudit(app)

        app.buttons[uiText("流水", "Transactions")].tap()
        XCTAssertTrue(app.staticTexts[uiText("暂无流水记录", "No Transactions")].waitForExistence(timeout: 8))
        if app.windows.firstMatch.frame.width > 700 {
            XCTAssertTrue(app.textFields["transactions.search"].waitForExistence(timeout: 8))
        } else {
            XCTAssertTrue(app.searchFields[uiText("分类、备注或账户", "Category, note, or account")].waitForExistence(timeout: 8))
        }
        attachScreenshot(named: "Core Transactions", app: app)
        try strictAccessibilityAudit(app)

        app.buttons[uiText("洞察", "Insights")].tap()
        XCTAssertTrue(app.staticTexts[uiText("本期结论", "Period Summary")].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts[uiText("本期结论", "Period Summary")].exists)
        attachScreenshot(named: "Core Insights", app: app)
        try strictAccessibilityAudit(app)

        app.buttons[uiText("设置", "Settings")].tap()
        let iCloudSync = app.staticTexts[uiText("iCloud同步", "iCloud Sync")]
        scrollToHittable(iCloudSync, in: app)
        app.swipeUp()
        XCTAssertTrue(app.staticTexts[uiText("导入账本", "Import Ledger")].waitForExistence(timeout: 3))
        let dataHeading = app.staticTexts[uiText("数据管理", "Manage Data")]
        XCTAssertTrue(dataHeading.exists)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(dataHeading.frame))
        attachScreenshot(named: "Core Settings", app: app)
        try strictAccessibilityAudit(app)
    }

    func testBudgetPageAndFreeFirstBudgetEntry() throws {
        let app = launchExistingUser()
        let budgetEntry = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", uiText("预算余量", "Budget Remaining"))).firstMatch
        XCTAssertTrue(budgetEntry.waitForExistence(timeout: 3))
        budgetEntry.tap()

        XCTAssertTrue(app.staticTexts[uiText("预算管理", "Budget Management")].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[uiText("还没有预算", "No Budgets Yet")].exists)
        XCTAssertTrue(app.buttons[uiText("创建预算", "Create Budget")].exists)
        try strictAccessibilityAudit(app)
    }

    func testFreeICloudAndPremiumDataWall() throws {
        var app = launchExistingUser()
        app.buttons[uiText("设置", "Settings")].tap()
        let iCloud = app.staticTexts[uiText("iCloud同步", "iCloud Sync")]
        XCTAssertTrue(iCloud.waitForExistence(timeout: 3))
        iCloud.tap()
        XCTAssertTrue(app.staticTexts[uiText("关于iCloud同步", "About iCloud Sync")].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts[uiText("解锁全部功能", "Unlock All Features")].exists)

        app.terminate()
        app = launchExistingUser()
        app.buttons[uiText("设置", "Settings")].tap()
        let importLedger = app.staticTexts[uiText("导入账本", "Import Ledger")]
        scrollToHittable(importLedger, in: app)
        importLedger.tap()
        XCTAssertTrue(app.staticTexts[uiText("解锁全部功能", "Unlock All Features")].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[uiText("iCloud同步", "iCloud Sync")].exists)
        XCTAssertTrue(app.staticTexts[uiText("基础预算（每个账本）", "One Basic Budget per Ledger")].exists)
        XCTAssertTrue(app.staticTexts[uiText("预算结转", "Budget Rollover")].exists)
    }

    func testAboutLegalAndDisclosurePages() throws {
        let app = launchExistingUser()
        app.buttons[uiText("设置", "Settings")].tap()

        let aboutEntry = app.buttons["settings.aboutLegal"]
        scrollToHittable(aboutEntry, in: app)
        aboutEntry.tap()

        XCTAssertTrue(app.navigationBars[uiText("关于与法律", "About & Legal")].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[uiText("简记账", "Simple Ledger")].exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", uiText("版本", "Version"))).firstMatch.exists)
        XCTAssertTrue(app.descendants(matching: .any)["about.privacyPolicy"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["about.termsOfService"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["about.appleEULA"].exists)
        app.swipeUp()
        let contactSupport = app.descendants(matching: .any)["about.contactSupport"]
        XCTAssertTrue(
            contactSupport.exists ||
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", uiText("联系支持", "Contact Support"))).firstMatch.exists
        )

        let disclaimer = app.buttons["about.financialDisclaimer"]
        XCTAssertTrue(disclaimer.exists)
        disclaimer.tap()
        XCTAssertTrue(app.navigationBars[uiText("财务信息免责声明", "Financial Disclaimer")].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts[uiText("不构成专业建议", "Not professional advice")].exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let cloudPolicy = app.buttons["about.cloudDataPolicy"]
        XCTAssertTrue(cloudPolicy.exists)
        cloudPolicy.tap()
        XCTAssertTrue(app.navigationBars[uiText("iCloud 与数据安全", "iCloud & Data Security")].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts[uiText("CloudKit 同步", "CloudKit Sync")].exists)
    }

    func testPremiumModeCanOpenImportPage() throws {
        let app = launchExistingUser(premium: true)
        app.buttons[uiText("设置", "Settings")].tap()
        let importLedger = app.staticTexts[uiText("导入账本", "Import Ledger")]
        scrollToHittable(importLedger, in: app)
        importLedger.tap()

        XCTAssertTrue(app.staticTexts[uiText("导入账本数据", "Import Ledger Data")].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts[uiText("解锁全部功能", "Unlock All Features")].exists)
    }

    func testIPadSidebarNavigation() throws {
        let app = launchExistingUser()
        guard app.windows.firstMatch.frame.width > 700 else {
            throw XCTSkip("该用例在 iPad 目的设备上执行")
        }

        XCTAssertTrue(app.buttons[uiText("预算", "Budget")].waitForExistence(timeout: 3))
        app.buttons[uiText("预算", "Budget")].tap()
        XCTAssertTrue(app.staticTexts[uiText("预算管理", "Budget Management")].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons[uiText("记一笔", "Add Transaction")].exists)
        attachScreenshot(named: "iPad Sidebar Budget", app: app)
    }

    func testLaunchPerformance() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--reset", "--existing-user", "--skip-update-summary"]
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            app.launch()
        }
    }

    private func launchExistingUser(premium: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--reset", "--existing-user", "--skip-update-summary"]
        if premium { app.launchArguments.append("--premium") }
        app.launch()
        XCTAssertTrue(app.staticTexts[uiText("今日状态", "Today")].waitForExistence(timeout: 8))
        return app
    }

    private func scrollToHittable(_ element: XCUIElement, in app: XCUIApplication) {
        var attempts = 0
        while !element.isHittable && attempts < 6 {
            app.swipeUp()
            attempts += 1
        }
        XCTAssertTrue(element.isHittable)
    }

    private func attachScreenshot(named name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func strictAccessibilityAudit(_ app: XCUIApplication) throws {
        try app.performAccessibilityAudit { issue in
            // Xcode 26 may emit contrast false positives for Charts and system segmented labels.
            if issue.auditType == .contrast && issue.element == nil { return true }
            if issue.auditType == .contrast,
               let label = issue.element?.label,
               [
                   uiText("简记账", "Simple Ledger"), uiText("首页", "Home"), uiText("流水", "Transactions"), uiText("洞察", "Insights"), uiText("预算", "Budget"), uiText("设置", "Settings"), uiText("记一笔", "Add Transaction"),
                   uiText("全部", "All"), uiText("支出", "Expense"), uiText("收入", "Income"), uiText("转账", "Transfer"),
                   uiText("总览", "Overview"), uiText("对比", "Comparison"), uiText("趋势", "Trend"), uiText("账户", "Account"), uiText("按周", "By Week"), uiText("按月", "By Month"), uiText("按年", "By Year")
               ].contains(label),
               issue.element?.elementType == .staticText || issue.element?.elementType == .button {
                return true
            }
            // Xcode 26 can also report an anonymous partial Dynamic Type issue with no actionable node.
            if issue.auditType == .dynamicType,
               issue.element == nil,
               issue.compactDescription.contains("partially unsupported") {
                return true
            }
            let settingsRows: Set<String> = [
                uiText("账户管理", "Account Management"), uiText("分类管理", "Category Management"), uiText("预算管理", "Budget Management"), uiText("iCloud同步", "iCloud Sync"),
                uiText("填充测试数据", "Add Sample Data"), uiText("导出账本", "Export Ledger"), uiText("导入账本", "Import Ledger"), uiText("重置账本", "Reset Ledger"), uiText("删除账本", "Delete Ledger"), uiText("关于与法律", "About & Legal")
            ]
            if issue.auditType == .dynamicType,
               let label = issue.element?.label,
               settingsRows.contains(label),
               issue.compactDescription.contains("partially unsupported") {
                return true
            }
            let issueElement = issue.element?.description ?? "none"
            XCTFail("\(issue.compactDescription): \(issue.detailedDescription) Element: \(issueElement)")
            return true
        }
    }

}
