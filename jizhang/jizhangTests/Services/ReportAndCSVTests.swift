import XCTest
import SwiftData
@testable import jizhang

@MainActor
final class ReportAndCSVTests: XCTestCase {
    func testLeapMonthIncludesBothMonthEndsButExcludesNextMonth() async throws {
        let container = try TestHelpers.createInMemoryContainer()
        let context = container.mainContext
        let ledger = TestHelpers.createFullTestLedger(context: context)
        let account = try XCTUnwrap(ledger.accounts?.first)
        let category = try XCTUnwrap(ledger.categories?.first { $0.type == .expense })
        let february = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2024, month: 2, day: 1)))
        let march = try XCTUnwrap(Calendar.current.date(byAdding: .month, value: 1, to: february))
        let rows: [(Date, Decimal)] = [
            (february.addingTimeInterval(-0.5), 1200), (february, 900),
            (march.addingTimeInterval(-0.5), 60), (march, 2000)
        ]
        let transactions = rows.map { date, amount in
            Transaction(ledger: ledger, amount: amount, date: date, type: .expense, fromAccount: account, category: category)
        }
        transactions.forEach { context.insert($0) }
        try context.save()
        let range = ReportPeriod.month.range(containing: february)
        let report = ReportViewModel(modelContext: context)
        report.selectedRange = .custom
        report.customStartDate = range.start
        report.customEndDate = range.end
        report.loadData(transactions: transactions, accounts: [account])
        for _ in 0..<200 where report.isLoading { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertFalse(report.isLoading)
        XCTAssertEqual(report.totalExpense, 960)
        XCTAssertEqual(report.monthOverMonthExpense?.previousAmount, 1200)
        XCTAssertEqual(report.monthOverMonthExpense?.difference, -240)
        XCTAssertEqual(report.monthOverMonthExpense?.changeRate, -20)
        XCTAssertEqual(report.monthCategoryComparisons.first?.currentAmount, 960)
        XCTAssertEqual(report.monthCategoryComparisons.first?.previousAmount, 1200)
        XCTAssertEqual(report.monthCategoryComparisons.first?.changeRate, -20)
    }

    func testNewExpenseHasNoPercentageWhenPreviousMonthWasZero() throws {
        let container = try TestHelpers.createInMemoryContainer()
        let context = container.mainContext
        let ledger = TestHelpers.createFullTestLedger(context: context)
        let account = try XCTUnwrap(ledger.accounts?.first)
        let category = try XCTUnwrap(ledger.categories?.first { $0.type == .expense })
        let expense = Transaction(ledger: ledger, amount: 36, type: .expense, fromAccount: account, category: category)
        context.insert(expense)
        let period = ChartDataProcessor.calculatePeriodComparison(
            currentTransactions: [expense], previousTransactions: [], type: .expense
        )
        XCTAssertEqual(period.difference, 36)
        XCTAssertNil(period.changeRate)
        let categories = ChartDataProcessor.calculateCategoryComparison(
            currentTransactions: [expense], previousTransactions: [], type: .expense
        )
        let item = try XCTUnwrap(categories.first)
        XCTAssertEqual(item.difference, 36)
        XCTAssertNil(item.changeRate)
        let reduced = ChartDataProcessor.calculatePeriodComparison(
            currentTransactions: [], previousTransactions: [expense], type: .expense
        )
        XCTAssertEqual(reduced.changeRate, -100)
    }

    func testCSVFilesKeepStableDatesAndAmountsWithLocalizedHeaders() throws {
        let container = try TestHelpers.createInMemoryContainer()
        let ledger = TestHelpers.createFullTestLedger(context: container.mainContext)
        let account = try XCTUnwrap(ledger.accounts?.first { $0.name == "现金" })
        let category = try XCTUnwrap(ledger.categories?.first { $0.name == "餐饮" })
        let date = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 2, day: 28, hour: 16)))
        let row = Transaction(ledger: ledger, amount: 12.34, date: date, type: .expense,
                              fromAccount: account, category: category, note: "午餐,飲み物 QA")
        container.mainContext.insert(row)
        let transactions = try XCTUnwrap(CSVExporter.exportToFile(transactions: [row], fileName: "模拟/家庭.csv"))
        let report = try XCTUnwrap(CSVExporter.exportReportToFile(
            totalIncome: 0, totalExpense: 12.34, netAmount: -12.34,
            categoryData: [CategoryData(categoryId: category.id, name: "餐饮,外卖", amount: 12.34,
                                        color: "#007AFF", percentage: 1)],
            reportType: .expense, startDate: date, endDate: date
        ))
        let isEnglish = Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true
        for file in [transactions, report] {
            XCTAssertEqual(file.pathExtension, "csv")
            XCTAssertTrue(try Data(contentsOf: file).starts(with: [0xEF, 0xBB, 0xBF]))
            let text = try String(contentsOf: file, encoding: .utf8)
            if file == report {
                XCTAssertTrue(text.contains(isEnglish
                    ? "2026-02-28 to 2026-02-28"
                    : "2026-02-28 至 2026-02-28"))
                XCTAssertTrue(text.contains(isEnglish ? "Net,-12.34\r\n" : "结余,-12.34\r\n"))
                XCTAssertTrue(text.contains("\"餐饮,外卖\",12.34,100.0%\r\n"))
                XCTAssertTrue(text.contains(isEnglish ? "Expense by Category" : "支出分类明细"))
            } else {
                let expectedType = isEnglish ? "Expense" : "支出"
                XCTAssertTrue(text.contains("2026-02-28 16:00:00,\(expectedType),餐饮,现金,12.34,\"午餐,飲み物 QA\"\r\n"))
                XCTAssertTrue(text.contains(isEnglish
                    ? "Date,Type,Category,Account,Amount,Note\r\n"
                    : "日期,类型,分类,账户,金额,备注\r\n"))
            }
            let attachment = XCTAttachment(contentsOfFile: file)
            attachment.name = file == report ? "report.csv" : "transactions.csv"
            attachment.lifetime = .keepAlways
            add(attachment)
            try FileManager.default.removeItem(at: file)
        }
    }
}
