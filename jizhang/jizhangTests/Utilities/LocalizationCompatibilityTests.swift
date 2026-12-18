import XCTest
import SwiftData
@testable import jizhang

@MainActor
final class LocalizationCompatibilityTests: XCTestCase {
    func testRuntimeLabelsFollowTheActiveAppLanguage() {
        let isEnglish = Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true
        XCTAssertEqual(AccountType.cash.displayName, isEnglish ? "Cash" : "现金")
        XCTAssertEqual(TransactionType.expense.displayName, isEnglish ? "Expense" : "支出")
        XCTAssertEqual(BudgetPeriod.monthly.displayName, isEnglish ? "Monthly" : "每月")
        XCTAssertEqual(TimeRange.thisMonth.displayName, isEnglish ? "This Month" : "本月")
        XCTAssertEqual(TransactionTimeRange.thisMonth.displayName, isEnglish ? "This Month" : "本月")
        XCTAssertEqual(ReportPeriod.month.displayName, isEnglish ? "By Month" : "按月")
        XCTAssertEqual(Tab.home.displayName, isEnglish ? "Home" : "首页")
        XCTAssertEqual(Tab.transactions.displayName, isEnglish ? "Transactions" : "流水")
        XCTAssertEqual(Tab.report.displayName, isEnglish ? "Insights" : "洞察")
        XCTAssertEqual(Tab.settings.displayName, isEnglish ? "Settings" : "设置")
        XCTAssertEqual(Tab.budget.displayName, isEnglish ? "Budget" : "预算")
    }

    func testNewStoreSeedUsesAppLanguageAndKeepsExistingNamesUntouched() throws {
        let container = try TestHelpers.createInMemoryContainer()
        let context = container.mainContext
        let existingLedger = Ledger(name: "我的中文账本")
        context.insert(existingLedger)
        let existingAccount = Account(ledger: existingLedger, name: "家庭现金", type: .cash)
        context.insert(existingAccount)
        let existingCategory = jizhang.Category(ledger: existingLedger, name: "自定义分类", type: .expense)
        context.insert(existingCategory)
        try context.save()

        let seededLedger = try DataInitializer(modelContext: context).initializeDefaultData()
        let isEnglish = Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true

        XCTAssertEqual(seededLedger.name, isEnglish ? "Everyday Ledger" : "日常账本")
        XCTAssertEqual(seededLedger.accounts?.first(where: { $0.type == .cash })?.name, isEnglish ? "Cash" : "现金")
        XCTAssertTrue((seededLedger.categories ?? []).contains {
            $0.type == .expense && $0.name == (isEnglish ? "Breakfast" : "早餐")
        })

        XCTAssertEqual(existingLedger.name, "我的中文账本")
        XCTAssertEqual(existingAccount.name, "家庭现金")
        XCTAssertEqual(existingCategory.name, "自定义分类")
    }

    func testRecommendationRecognizesBothSeedLanguagesWithoutRenaming() throws {
        let container = try TestHelpers.createInMemoryContainer()
        let context = container.mainContext
        let service = SmartRecommendationService(modelContext: context)
        XCTAssertEqual(AppLocalization.seedNames(for: "午餐"), ["午餐", "Lunch"])
        for name in AppLocalization.seedNames(for: "工资") {
            let ledger = Ledger(name: "QA")
            context.insert(ledger)
            let wrongType = jizhang.Category(ledger: ledger, name: name, type: .expense)
            let intended = jizhang.Category(ledger: ledger, name: name, type: .income)
            let custom = jizhang.Category(ledger: ledger, name: name + " QA", type: .income)
            context.insert(wrongType)
            context.insert(intended)
            context.insert(custom)
            try context.save()
            XCTAssertEqual(service.suggestCategory(for: .income, ledger: ledger)?.id, intended.id)
            XCTAssertEqual(intended.name, name)
            XCTAssertEqual(custom.name, name + " QA")
        }
    }

    func testOneAccountAndTransactionDoNotUsePluralSentences() {
        let english = Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true
        let statistics = LedgerExportService.ExportStatistics(accountCount: 1, categoryCount: 1,
                                                              transactionCount: 1, budgetCount: 0, tagCount: 0)
        let text = statistics.summary
        XCTAssertTrue(text.contains(english ? "Accounts (1)" : "1 个账户"))
        XCTAssertTrue(text.contains(english ? "Transactions (1)" : "1 笔交易"))
        XCTAssertFalse(text.contains("1 accounts"))
        XCTAssertFalse(text.contains("1 transactions"))
    }

    func testAdditionalLedgerSeedsAndValidationUseActiveLanguage() throws {
        let container = try TestHelpers.createInMemoryContainer()
        let context = container.mainContext
        let first = try DataInitializer(modelContext: context).initializeDefaultData()
        let manager = SubscriptionManager(startStoreKit: false)
        try LedgerViewModel(modelContext: context).createLedger(
            name: "QA 旅行", currencyCode: "USD", colorHex: "#007AFF",
            iconName: "book.fill", subscriptionManager: manager
        )
        let additional = try XCTUnwrap(context.fetch(FetchDescriptor<Ledger>()).first { $0.id != first.id })
        let categories = try XCTUnwrap(additional.categories)
        let english = Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true
        XCTAssertEqual(additional.name, "QA 旅行")
        XCTAssertTrue(categories.contains { $0.name == (english ? "Coffee" : "咖啡") })
        if english {
            for category in categories {
                XCTAssertNil(category.name.range(of: "[一-鿿]", options: .regularExpression), category.name)
            }
        }
        let model = AddTransactionViewModel()
        model.amount = 1
        XCTAssertEqual(model.validationError, english ? "Choose an account." : "请选择账户")
        model.type = .transfer
        XCTAssertEqual(model.validationError, english ? "Choose a source account." : "请选择转出账户")
    }
}
