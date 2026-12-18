import XCTest

@MainActor
final class LocalizationSmokeUITests: XCTestCase {
    func testEnglishHomeAndPrimaryNavigation() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "--uitesting", "--reset", "--existing-user", "--skip-update-summary"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 10))
        let budget = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Budget Remaining")).firstMatch
        XCTAssertTrue(budget.waitForExistence(timeout: 5))
        XCTAssertTrue(budget.label.contains("Set a category budget to see what’s left."))
        XCTAssertFalse(app.staticTexts["Tip: Start by setting budgets for the expense categories you use most."].exists)
        for label in ["Home", "Transactions", "Insights", "Settings"] {
            XCTAssertTrue(app.buttons[label].waitForExistence(timeout: 5), "Missing English tab label: \(label)")
        }

        let zero = Decimal.zero.formatted(.currency(code: "CNY").locale(Locale(identifier: "en_US")))
        for label in ["Spent this month", "Income this month"] {
            let row = app.staticTexts[label]
            XCTAssertTrue(row.exists)
            XCTAssertEqual(row.value as? String, zero)
        }
        attachScreenshot(of: app, named: "English Home")
        app.buttons["Transactions"].tap()
        XCTAssertTrue(app.staticTexts["No Transactions"].waitForExistence(timeout: 5))
        attachScreenshot(of: app, named: "English Transactions")
    }

    func testSwitchLanguageKeepsLedgerAndTransactions() {
        let app = XCUIApplication()
        func launch(_ language: String, _ region: String, reset: Bool = false) {
            app.launchArguments = ["--uitesting", "--existing-user", "--skip-update-summary",
                                   "-AppleLanguages", "(\(language))", "-AppleLocale", region]
            if reset { app.launchArguments.append("--reset") }
            app.launch()
            let update = app.buttons[language == "en" ? "Got It" : "知道了"]
            if !reset && update.waitForExistence(timeout: 2) { update.tap() }
            let today = app.staticTexts["home.today"]
            XCTAssertTrue(today.waitForExistence(timeout: 8))
            XCTAssertEqual(today.label, language == "en" ? "Today" : "今日状态")
            XCTAssertTrue(app.buttons["ledger.switcher"].firstMatch.label.contains("日常账本"))
        }

        launch("zh-Hans", "zh_CN", reset: true)
        app.buttons["tab.addTransaction"].tap()
        UITestHelpers(app: app).enterAmount("36.25")
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["流水已保存"].waitForExistence(timeout: 5))
        app.terminate()
        launch("en", "en_US")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "36.25")).firstMatch.exists)
        app.buttons["Transactions"].tap()
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "transaction.row.")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        let transactionID = row.identifier
        XCTAssertFalse(transactionID.isEmpty)
        attachScreenshot(of: app, named: "Existing Chinese ledger in English")
        app.terminate()
        launch("zh-Hans", "zh_CN")
        app.buttons["流水"].tap()
        XCTAssertTrue(app.buttons[transactionID].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "36.25")).firstMatch.exists)
    }

    func testAccessibilitySizeAmountAndHome() {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting", "--reset", "--existing-user", "--skip-update-summary",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.staticTexts["home.today"].waitForExistence(timeout: 10))
        attachScreenshot(of: app, named: "Accessibility Home")
        app.buttons["tab.addTransaction"].tap()
        let field = app.textFields["transaction.amount"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("1234567.89")
        app.buttons["transaction.amount.done"].tap()
        XCTAssertEqual(field.value as? String, "1234567.89")
        XCTAssertTrue(app.buttons[uiText("保存", "Save")].isHittable)
        let cancel = app.buttons[uiText("取消", "Cancel")].firstMatch
        let heading = app.staticTexts[uiText("记一笔", "Add Transaction")].firstMatch
        XCTAssertTrue(heading.waitForExistence(timeout: 3))
        XCTAssertFalse(cancel.frame.intersects(heading.frame))
        attachScreenshot(of: app, named: "Accessibility Amount")

        let account = app.buttons["transaction.selection.账户"]
        let category = app.buttons["transaction.selection.分类"]
        for _ in 0..<4 where !category.isHittable { app.swipeUp() }
        XCTAssertTrue(category.isHittable)
        XCTAssertTrue(account.isHittable)
        XCTAssertLessThanOrEqual(account.frame.maxY, category.frame.minY)
        attachScreenshot(of: app, named: "Accessibility Fields")
        category.tap()
        let title = app.staticTexts[uiText("选择分类", "Choose Category")]
        let done = app.buttons[uiText("完成", "Done")].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 4))
        XCTAssertTrue(done.isHittable)
        XCTAssertFalse(title.frame.intersects(done.frame))
        attachScreenshot(of: app, named: "Accessibility Grid")
        done.tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 4))
        XCTAssertEqual(field.value as? String, "1234567.89")
    }

    private func attachScreenshot(of app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
