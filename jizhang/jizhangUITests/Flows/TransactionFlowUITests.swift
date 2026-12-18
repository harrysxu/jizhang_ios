import XCTest

@MainActor
final class TransactionFlowUITests: XCTestCase {
    private var app: XCUIApplication!
    private var helper: UITestHelpers!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        helper = UITestHelpers(app: app)
        helper.launchApp(resetState: true)
    }

    override func tearDownWithError() throws {
        app = nil
        helper = nil
    }

    func testAddExpenseTransaction() throws {
        openAddTransaction()
        helper.enterAmount("50")
        app.buttons[uiText("保存", "Save")].tap()

        XCTAssertTrue(app.staticTexts[uiText("流水已保存", "Transaction Saved")].waitForExistence(timeout: 5))
        app.buttons[uiText("流水", "Transactions")].tap()
        XCTAssertTrue(amountText(containing: "50").waitForExistence(timeout: 5))
    }

    func testAddIncomeTransaction() throws {
        openAddTransaction()
        app.buttons[uiText("收入", "Income")].tap()
        helper.enterAmount("5000")
        app.buttons[uiText("保存", "Save")].tap()

        XCTAssertTrue(app.staticTexts[uiText("流水已保存", "Transaction Saved")].waitForExistence(timeout: 5))
        app.buttons[uiText("流水", "Transactions")].tap()
        XCTAssertTrue(amountText(containing: "5,000").waitForExistence(timeout: 5))
    }

    func testAddTransferTransaction() throws {
        openAddTransaction()
        app.buttons[uiText("转账", "Transfer")].tap()
        helper.enterAmount("100")

        let destination = app.buttons["transaction.selection.转入账户"]
        XCTAssertTrue(destination.waitForExistence(timeout: 3))
        destination.tap()
        let destinationAccount = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "account.picker.")
        ).firstMatch
        XCTAssertTrue(destinationAccount.waitForExistence(timeout: 3))
        destinationAccount.tap()

        app.buttons[uiText("保存", "Save")].tap()
        XCTAssertTrue(app.staticTexts[uiText("流水已保存", "Transaction Saved")].waitForExistence(timeout: 5))
        app.buttons[uiText("流水", "Transactions")].tap()
        XCTAssertTrue(app.staticTexts[uiText("转账", "Transfer")].waitForExistence(timeout: 5))
        XCTAssertTrue(amountText(containing: "100").exists)
    }

    func testDetailBackPreservesSearch() {
        let note = "QA-Nav"
        createExpense(amount: "29")
        createExpense(amount: "42", note: note)
        let rows = transactionRows
        XCTAssertEqual(rows.count, 2)
        let usesInlineSearch = app.textFields["transactions.search"].exists
        let search = searchTransactions(for: note)
        XCTAssertTrue(rows.element(boundBy: 1).waitForNonExistence(timeout: 4))
        XCTAssertEqual(rows.count, 1)
        let id = rows.firstMatch.identifier
        let result = app.buttons[id]

        func assertFilterPreserved() {
            XCTAssertTrue(result.waitForExistence(timeout: 4))
            XCTAssertTrue(search.waitForExistence(timeout: 4))
            XCTAssertEqual(search.value as? String, note)
            XCTAssertEqual(rows.count, 1)
        }

        result.tap()
        let back = detailBackButton()
        XCTAssertTrue(app.staticTexts[note].firstMatch.exists)
        helper.takeScreenshot(name: "Filtered transaction detail")
        back.tap()
        assertFilterPreserved()

        if !usesInlineSearch {
            result.tap()
            _ = detailBackButton()
            let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
            edge.press(forDuration: 0.05, thenDragTo: end)
            assertFilterPreserved()
        }
    }

    func testDetailFromListAndHome() {
        let amount = "35.25"
        createExpense(amount: amount)
        openNewestTransaction()
        detailBackButton().tap()
        XCTAssertTrue(amountText(containing: amount).waitForExistence(timeout: 4))

        app.buttons[uiText("首页", "Home")].tap()
        let recent = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", amount)).firstMatch
        XCTAssertTrue(recent.waitForExistence(timeout: 4))
        if !recent.isHittable { app.swipeUp() }
        recent.tap()
        detailBackButton().tap()
        XCTAssertTrue(recent.waitForExistence(timeout: 4))
    }

    func testDetailAmountAtAccessibilitySize() {
        let note = "QA-Large"
        createExpense(amount: "13", note: note)
        app.terminate()
        app.launchArguments.removeAll { $0 == "--reset" }
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let update = app.buttons[uiText("知道了", "Got It")].firstMatch
        if update.waitForExistence(timeout: 3) { update.tap() }
        helper.switchToTab(uiText("流水", "Transactions"))
        let search = searchTransactions(for: note)
        XCTAssertTrue(transactionRows.firstMatch.isHittable)
        helper.takeScreenshot(name: "Accessible search results")
        openNewestTransaction()
        let back = detailBackButton()
        let label = app.staticTexts[uiText("金额", "Amount")].firstMatch
        let amount = amountText(containing: "13.00")
        XCTAssertTrue(label.exists && amount.exists)
        XCTAssertGreaterThanOrEqual(amount.frame.minY, label.frame.maxY)
        XCTAssertLessThan(amount.frame.height, label.frame.height * 1.4, "金额应完整显示在一行")
        helper.takeScreenshot(name: "Accessible transaction detail")
        back.tap()
        XCTAssertTrue(transactionRows.firstMatch.waitForExistence(timeout: 4))
        XCTAssertEqual(search.value as? String, note)
    }

    func testEditTransaction() throws {
        createExpense(amount: "42")
        openNewestTransaction()
        XCTAssertTrue(app.staticTexts[uiText("交易详情", "Transaction Details")].waitForExistence(timeout: 3))

        app.buttons[uiText("编辑", "Edit")].tap()
        let amount = app.textFields["transaction.amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 3))
        amount.tap()
        let clearAmount = app.buttons["transaction.amount.clear"]
        XCTAssertTrue(clearAmount.waitForExistence(timeout: 3))
        clearAmount.tap()
        let amountIsEmpty = NSPredicate { _, _ in
            guard let value = amount.value as? String else { return true }
            return value.isEmpty || value == "0"
        }
        expectation(for: amountIsEmpty, evaluatedWith: amount)
        waitForExpectations(timeout: 3)
        amount.typeText("84")
        XCTAssertEqual(amount.value as? String, "84")
        dismissAmountKeyboard()
        XCTAssertTrue(app.buttons["transaction.selection.分类"].isHittable)
        helper.takeScreenshot(name: "Edit transaction details")
        app.buttons[uiText("确认修改", "Confirm Changes")].tap()

        XCTAssertTrue(amountText(containing: "84").waitForExistence(timeout: 5))
    }

    func testDeleteAndUndoTransaction() throws {
        createExpense(amount: "36")
        openNewestTransaction()
        app.buttons[uiText("删除交易", "Delete Transaction")].tap()
        XCTAssertTrue(app.alerts[uiText("确认删除", "Confirm Deletion")].waitForExistence(timeout: 3))
        app.alerts[uiText("确认删除", "Confirm Deletion")].buttons[uiText("删除", "Delete")].tap()

        XCTAssertTrue(app.staticTexts[uiText("流水已删除", "Transaction Deleted")].waitForExistence(timeout: 5))
        app.buttons[uiText("撤销", "Undo")].tap()
        XCTAssertTrue(amountText(containing: "36").waitForExistence(timeout: 5))
    }

    func testCategorySelection() throws {
        openAddTransaction()
        let category = app.buttons["transaction.selection.分类"]
        XCTAssertTrue(category.waitForExistence(timeout: 3))
        category.tap()

        XCTAssertTrue(app.staticTexts[uiText("选择分类", "Choose Category")].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons[uiText("午餐", "Lunch")].waitForExistence(timeout: 3))
        app.buttons[uiText("午餐", "Lunch")].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", uiText("午餐", "Lunch"))).firstMatch.waitForExistence(timeout: 3))
    }

    func testDateSelectionPage() throws {
        openAddTransaction()
        app.buttons[uiText("更多字段", "More Details")].tap()
        let date = app.buttons["transaction.selection.日期"]
        XCTAssertTrue(date.waitForExistence(timeout: 3))
        date.tap()
        XCTAssertTrue(app.navigationBars[uiText("选择日期", "Choose Date")].waitForExistence(timeout: 3))
        XCTAssertTrue(app.datePickers.firstMatch.exists)
    }

    func testNoteInput() throws {
        openAddTransaction()
        enterNote("QA-Note")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "QA-Note")).firstMatch.waitForExistence(timeout: 3))
    }

    private func enterNote(_ value: String) {
        app.buttons[uiText("更多字段", "More Details")].tap()
        let note = app.buttons["transaction.selection.备注"]
        XCTAssertTrue(note.waitForExistence(timeout: 3))
        note.tap()

        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.typeText(value)
        app.windows.firstMatch.buttons[uiText("完成", "Done")].tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 3))
    }

    func testRejectedAmountCannotSavePreviousValue() {
        openAddTransaction()
        let amount = app.textFields["transaction.amount"]
        amount.tap()
        amount.typeText("988.24")
        let save = app.buttons[uiText("保存", "Save")]
        XCTAssertTrue(save.isEnabled)
        amount.typeText("7")
        XCTAssertFalse(save.isEnabled)
        app.buttons["transaction.amount.clear"].tap()
        amount.typeText("12")
        XCTAssertEqual(amount.value as? String, "12")
        XCTAssertTrue(save.isEnabled)
    }

    func testCancelNotePreservesDraftAndLargeAmount() {
        openAddTransaction()
        let amount = app.textFields["transaction.amount"]
        amount.tap()
        amount.typeText("9999999.99")
        XCTAssertEqual(amount.value as? String, "9999999.99")
        dismissAmountKeyboard()
        XCTAssertEqual(amount.value as? String, "9999999.99")
        let category = app.buttons["transaction.selection.分类"]
        category.tap()
        let snack = uiText("零食饮料", "Snacks & Drinks")
        let item = app.buttons[snack]
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        if !item.isHittable { app.swipeUp() }
        XCTAssertTrue(item.isHittable)
        helper.takeScreenshot(name: "Category grid")
        item.tap()
        XCTAssertTrue(item.waitForNonExistence(timeout: 4))
        XCTAssertTrue(category.label.contains(snack))
        XCTAssertEqual(amount.value as? String, "9999999.99")
        helper.takeScreenshot(name: "Large amount")
        app.buttons[uiText("更多字段", "More Details")].tap()
        let note = app.buttons["transaction.selection.备注"]
        if !note.isHittable { app.swipeUp() }
        note.tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.typeText("Keep me")
        app.buttons[uiText("完成", "Done")].firstMatch.tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 3))
        XCTAssertTrue(note.label.contains("Keep me"))
        note.tap()
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.typeText("Discard")
        app.buttons[uiText("取消", "Cancel")].firstMatch.tap()
        XCTAssertTrue(editor.waitForNonExistence(timeout: 3))
        XCTAssertTrue(note.label.contains("Keep me"))
        XCTAssertFalse(note.label.contains("Discard"))
    }

    private func openAddTransaction() {
        let add = app.buttons["tab.addTransaction"]
        XCTAssertTrue(add.waitForExistence(timeout: 3))
        add.tap()
        XCTAssertTrue(app.textFields["transaction.amount"].waitForExistence(timeout: 3))
    }

    private func createExpense(amount: String, note: String? = nil) {
        openAddTransaction()
        if let note {
            if app.buttons["transaction.amount.done"].waitForExistence(timeout: 2) { dismissAmountKeyboard() }
            enterNote(note)
        }
        helper.enterAmount(amount)
        app.buttons[uiText("保存", "Save")].tap()
        XCTAssertTrue(app.staticTexts[uiText("流水已保存", "Transaction Saved")].waitForExistence(timeout: 5))
        app.buttons[uiText("流水", "Transactions")].tap()
        XCTAssertTrue(amountText(containing: amount).waitForExistence(timeout: 5))
    }

    private func detailBackButton() -> XCUIElement {
        let title = uiText("交易详情", "Transaction Details")
        XCTAssertTrue(app.staticTexts[title].firstMatch.waitForExistence(timeout: 4))
        let back = app.buttons.matching(NSPredicate(
            format: "identifier == %@ OR label IN %@", "BackButton", ["返回", "Back"]
        ))
        XCTAssertEqual(back.count, 1, "详情页只应有一个返回入口")
        XCTAssertTrue(back.firstMatch.isHittable)
        XCTAssertTrue(app.navigationBars[title].buttons[uiText("编辑", "Edit")].isHittable)
        return back.firstMatch
    }

    private var transactionRows: XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "transaction.row."))
    }

    private func searchTransactions(for note: String) -> XCUIElement {
        let inline = app.textFields["transactions.search"]
        let search = inline.exists ? inline : app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 4))
        search.tap()
        search.typeText(note)
        return search
    }

    private func openNewestTransaction() {
        let row = transactionRows.firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        row.tap()
    }

    private func amountText(containing value: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", value)).firstMatch
    }

    private func dismissAmountKeyboard() {
        let done = app.buttons["transaction.amount.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 2))
        done.tap()
    }
}
