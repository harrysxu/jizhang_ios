import XCTest

@MainActor
final class LedgerQuotaUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func openDrawer() {
        let switcher = app.buttons["ledger.switcher"].firstMatch
        XCTAssertTrue(switcher.waitForExistence(timeout: 10))
        switcher.tap()
        XCTAssertTrue(app.buttons[uiText("管理账本", "Manage Ledgers")].waitForExistence(timeout: 5))
    }

    private func create(_ name: String, button: String = "ledger.create") {
        app.buttons[button].tap()
        XCTAssertTrue(app.staticTexts[uiText("创建账本", "Create Ledger")].waitForExistence(timeout: 5))
        let field = app.textFields["ledger.name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(name)
        app.buttons[uiText("保存", "Save")].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testLedgerAppearanceHasLocalizedSelectedLabels() {
        UITestHelpers(app: app).launchApp()
        openDrawer()
        app.buttons["ledger.create"].firstMatch.tap()
        let folder = app.buttons["ledger.icon.folder.fill"]
        XCTAssertTrue(folder.waitForExistence(timeout: 5))
        XCTAssertEqual(folder.label, uiText("文件夹", "Folder"))
        XCTAssertTrue(app.buttons["ledger.color.#FF3B30"].isSelected)
        XCTAssertFalse(app.buttons["ledger.color.#007AFF"].isSelected)
        folder.tap()
        XCTAssertTrue(folder.isSelected)
        let yellow = app.buttons["ledger.color.#FFCC00"]
        if !yellow.isHittable { app.swipeUp() }
        XCTAssertEqual(yellow.label, uiText("黄色", "Yellow"))
        yellow.tap()
        XCTAssertTrue(yellow.isSelected)
        XCTAssertFalse(app.buttons["ledger.color.#007AFF"].isSelected)
        capture("ledger-colors")
        app.buttons[uiText("取消", "Cancel")].tap()
        XCTAssertTrue(folder.waitForNonExistence(timeout: 4))
    }

    func testFreeSecondThirdFourthAndSwitch() {
        UITestHelpers(app: app).launchApp()
        openDrawer()
        create("Family")
        app.buttons[uiText("管理账本", "Manage Ledgers")].tap()
        XCTAssertTrue(app.staticTexts[uiText("账本管理", "Ledger Management")].waitForExistence(timeout: 4))
        create("Travel", button: "ledger.management.create")
        XCTAssertTrue(app.staticTexts["Travel"].firstMatch.waitForExistence(timeout: 5))
        capture("ledger-management")
        app.buttons["ledger.management.create"].tap()
        XCTAssertTrue(app.staticTexts[uiText("升级高级版", "Upgrade to Premium")].waitForExistence(timeout: 5))
        app.buttons[uiText("关闭", "Close")].tap()
        app.buttons[uiText("返回", "Back")].tap()
        XCTAssertTrue(app.buttons[uiText("管理账本", "Manage Ledgers")].waitForExistence(timeout: 5))
        capture("ledger-three")
        app.buttons["ledger.create"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[uiText("升级高级版", "Upgrade to Premium")].waitForExistence(timeout: 5))
        app.buttons[uiText("关闭", "Close")].tap()
        let travel = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Travel")).firstMatch
        XCTAssertTrue(travel.waitForExistence(timeout: 4))
        travel.tap()
        XCTAssertTrue(app.buttons[uiText("管理账本", "Manage Ledgers")].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["ledger.switcher"].firstMatch.label.contains("Travel"))
        UITestHelpers(app: app).addExpense(amount: "12", category: "餐饮")
    }

    func testArchivedLedgerShowsReadableMonthlyCounts() {
        UITestHelpers(app: app).launchApp()
        openDrawer()
        create("QA-Archive")
        app.buttons[uiText("管理账本", "Manage Ledgers")].tap()
        let menu = app.buttons[uiText("管理QA-Archive", "Manage QA-Archive")].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.tap()
        let archive = app.buttons[uiText("归档", "Archive")].firstMatch
        XCTAssertTrue(archive.waitForExistence(timeout: 4))
        archive.tap()
        let badge = app.staticTexts[uiText("已归档", "Archived")].firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[uiText("已归档账本", "Archived Ledgers")].firstMatch.exists)
        let row = app.cells.containing(.staticText, identifier: "QA-Archive").firstMatch
        let accounts = row.staticTexts[uiText("1 个账户", "Accounts (1)")].firstMatch
        let monthly = row.staticTexts[uiText("本月 0 笔交易", "Entries this month (0)")].firstMatch
        XCTAssertTrue(accounts.waitForExistence(timeout: 4))
        XCTAssertTrue(monthly.exists)
        XCTAssertGreaterThan(accounts.frame.width, accounts.frame.height)
        XCTAssertFalse(badge.frame.intersects(accounts.frame))
        XCTAssertFalse(badge.frame.intersects(monthly.frame))
        capture("ledger-archived-monthly-counts")
    }

    func testOverQuotaOnFreeRelaunch() {
        UITestHelpers(app: app).launchApp(premium: true)
        openDrawer()
        for name in ["Travel", "Family", "Old"] { create(name) }
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Old")).firstMatch.tap()
        XCTAssertTrue(app.buttons[uiText("管理账本", "Manage Ledgers")].waitForNonExistence(timeout: 4))
        app.terminate()
        app.launchArguments = ["--uitesting", "--existing-user", "--skip-update-summary"]
        app.launch()
        let summary = app.buttons[uiText("知道了", "Got It")]
        if summary.waitForExistence(timeout: 6) { summary.tap() }
        openDrawer()
        XCTAssertTrue(app.buttons["ledger.switcher"].firstMatch.label.contains("Old"))
        XCTAssertTrue(app.staticTexts["ledger.quota"].firstMatch.label.contains(uiText("4 个账本", "4 ledgers")))
        capture("ledger-over-quota")
        app.buttons["ledger.create"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[uiText("升级高级版", "Upgrade to Premium")].waitForExistence(timeout: 5))
        app.buttons[uiText("关闭", "Close")].tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Family")).firstMatch.tap()
        XCTAssertTrue(app.buttons[uiText("管理账本", "Manage Ledgers")].waitForNonExistence(timeout: 5))
        app.buttons[uiText("设置", "Settings")].tap()
        let export = app.staticTexts[uiText("导出账本", "Export Ledger")].firstMatch
        if !export.isHittable { app.swipeUp() }
        export.tap()
        let selection = app.staticTexts["ledger.export.selection"]
        XCTAssertTrue(selection.waitForExistence(timeout: 6))
        XCTAssertEqual(selection.label, uiText("选择要导出的账本", "Choose a Ledger to Export"))
        XCTAssertTrue(app.buttons["ledger.export.backup"].isEnabled)
        capture("ledger-backup")
    }
}
