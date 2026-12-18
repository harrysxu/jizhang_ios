import XCTest
@testable import jizhang

@MainActor
final class WidgetAndIntentLocalizationTests: XCTestCase {
    func testOldWidgetDataAndCurrencyRoundTrip() throws {
        let row = WidgetTransaction(id: UUID(), amount: 12.34, categoryName: "ランチ",
                                    categoryIcon: "fork.knife", date: .now, type: "expense", note: "QA")
        let data = WidgetData(currencyCode: "usd", todayExpense: 12.34, todayIncome: 0,
                              monthExpense: 12.34, monthIncome: 0, todayBudget: 15,
                              monthBudget: 100, budgetUsagePercentage: 0.1234,
                              recentTransactions: [row], lastUpdateTime: .now, ledgerName: "家庭 QA")
        let encoded = try JSONEncoder().encode(data)
        let decoded = try JSONDecoder().decode(WidgetData.self, from: encoded)
        XCTAssertEqual(decoded.currencyCode, "USD")
        XCTAssertEqual(decoded.recentTransactions.first?.displayAmount(
            currencyCode: decoded.currencyCode, locale: Locale(identifier: "en_US")), "-$12.34")
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        legacy.removeValue(forKey: "currencyCode")
        let previous = try JSONDecoder().decode(WidgetData.self, from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertEqual(previous.currencyCode, "CNY")
        XCTAssertEqual(previous.ledgerName, "家庭 QA")
        XCTAssertEqual(previous.recentTransactions.first?.id, row.id)
        XCTAssertEqual(previous.todayExpense, data.todayExpense)
        XCTAssertFalse(WidgetData.empty().hasBudget)
        XCTAssertEqual(WidgetData.empty().budgetPercentText, "")
        XCTAssertEqual(data.budgetProgress, 0.1234)
    }

    func testSpokenAmountsRespectLedgerPrecision() {
        XCTAssertEqual(AddExpenseIntent.validatedAmount(19.99, currencyCode: "USD"), Decimal(1999) / 100)
        XCTAssertEqual(AddExpenseIntent.validatedAmount(120, currencyCode: "JPY"), 120)
        for value in [0, -1, 0.001, 10000000, Double.infinity, .nan] {
            XCTAssertNil(AddExpenseIntent.validatedAmount(value, currencyCode: "EUR"))
        }
        XCTAssertNil(AddExpenseIntent.validatedAmount(120.5, currencyCode: "JPY"))
    }

    func testIntentRepliesUseLedgerCurrencyAndLocalizedCounts() {
        let english = Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true
        for code in ["USD", "CNY", "JPY", "HKD", "EUR"] {
            let amount = Decimal(12).formatted(.currency(code: code))
            XCTAssertTrue(AddExpenseIntent.confirmation(12, currencyCode: code).contains(amount))
            let one = GetTodayExpenseIntent.response(12, count: 1, currencyCode: code)
            let many = GetTodayExpenseIntent.response(12, count: 2, currencyCode: code)
            XCTAssertTrue(one.contains(amount) && one.contains(english ? "one transaction" : "1 笔"))
            XCTAssertTrue(many.contains(amount) && many.contains(english ? "2 transactions" : "2笔"))
            let summary = BudgetSummary(totalBudget: 100, coveredExpense: 112, uncoveredExpense: 0,
                                        remaining: -12, safeDaily: 0, activeBudgetCount: 1)
            let response = GetBudgetIntent.response(summary, currencyCode: code)
            XCTAssertTrue(response.contains(amount))
            XCTAssertTrue(response.contains(english ? "over by" : "已超支"))
        }
        XCTAssertEqual(GetTodayExpenseIntent.response(0, count: 0, currencyCode: "USD"),
                       english ? "No spending recorded today" : "今天还没有支出记录")
    }
}
