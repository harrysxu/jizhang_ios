//
//  WidgetData.swift
//  jizhangWidget
//
//  Created by Cursor on 2026/1/24.
//

import Foundation

enum WidgetLocalization {
    static func string(_ key: String) -> String {
        NSLocalizedString(key, tableName: "Localizable", bundle: .main, value: key, comment: "")
    }
}

/// Widget数据模型 (简化版本，用于跨进程传输)
struct WidgetData: Codable {
    /// ISO 4217 code for the current ledger. Older widget payloads decode as CNY.
    let currencyCode: String
    /// 今日总支出
    let todayExpense: Decimal
    
    /// 今日总收入
    let todayIncome: Decimal
    
    /// 本月总支出
    let monthExpense: Decimal
    
    /// 本月总收入
    let monthIncome: Decimal
    
    /// 今日预算
    let todayBudget: Decimal
    
    /// 本月预算
    let monthBudget: Decimal
    
    /// 预算使用百分比 (0.0-1.0+)
    let budgetUsagePercentage: Double
    
    /// 最近交易列表
    let recentTransactions: [WidgetTransaction]
    
    /// 最后更新时间
    let lastUpdateTime: Date
    
    /// 当前账本名称
    let ledgerName: String

    init(
        currencyCode: String = "CNY",
        todayExpense: Decimal,
        todayIncome: Decimal,
        monthExpense: Decimal,
        monthIncome: Decimal,
        todayBudget: Decimal,
        monthBudget: Decimal,
        budgetUsagePercentage: Double,
        recentTransactions: [WidgetTransaction],
        lastUpdateTime: Date,
        ledgerName: String
    ) {
        self.currencyCode = currencyCode.uppercased()
        self.todayExpense = todayExpense
        self.todayIncome = todayIncome
        self.monthExpense = monthExpense
        self.monthIncome = monthIncome
        self.todayBudget = todayBudget
        self.monthBudget = monthBudget
        self.budgetUsagePercentage = budgetUsagePercentage
        self.recentTransactions = recentTransactions
        self.lastUpdateTime = lastUpdateTime
        self.ledgerName = ledgerName
    }

    private enum CodingKeys: String, CodingKey {
        case currencyCode, todayExpense, todayIncome, monthExpense, monthIncome
        case todayBudget, monthBudget, budgetUsagePercentage, recentTransactions
        case lastUpdateTime, ledgerName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            currencyCode: try container.decodeIfPresent(String.self, forKey: .currencyCode) ?? "CNY",
            todayExpense: try container.decode(Decimal.self, forKey: .todayExpense),
            todayIncome: try container.decode(Decimal.self, forKey: .todayIncome),
            monthExpense: try container.decode(Decimal.self, forKey: .monthExpense),
            monthIncome: try container.decode(Decimal.self, forKey: .monthIncome),
            todayBudget: try container.decode(Decimal.self, forKey: .todayBudget),
            monthBudget: try container.decode(Decimal.self, forKey: .monthBudget),
            budgetUsagePercentage: try container.decode(Double.self, forKey: .budgetUsagePercentage),
            recentTransactions: try container.decode([WidgetTransaction].self, forKey: .recentTransactions),
            lastUpdateTime: try container.decode(Date.self, forKey: .lastUpdateTime),
            ledgerName: try container.decode(String.self, forKey: .ledgerName)
        )
    }
    
    var hasBudget: Bool { monthBudget > 0 }

    var budgetProgress: Double {
        guard hasBudget, budgetUsagePercentage.isFinite else { return 0 }
        return min(1, max(0, budgetUsagePercentage))
    }

    var budgetPercentText: String {
        guard hasBudget, budgetUsagePercentage.isFinite else { return "" }
        return budgetUsagePercentage.formatted(.percent.precision(.fractionLength(0)))
    }

    /// 初始化空数据
    static func empty() -> WidgetData {
        WidgetData(
            todayExpense: 0,
            todayIncome: 0,
            monthExpense: 0,
            monthIncome: 0,
            todayBudget: 0,
            monthBudget: 0,
            budgetUsagePercentage: 0,
            recentTransactions: [],
            lastUpdateTime: Date(),
            ledgerName: WidgetLocalization.string("默认账本")
        )
    }
}

/// 简化的交易模型 (用于Widget显示)
struct WidgetTransaction: Codable, Identifiable, Hashable {
    let id: UUID
    let amount: Decimal
    let categoryName: String
    let categoryIcon: String
    let date: Date
    let type: String  // "expense" or "income" or "transfer"
    let note: String?
    
    /// 显示金额 (带符号)
    func displayAmount(currencyCode: String, locale: Locale = .current) -> String {
        let prefix = type == "expense" ? "-" : (type == "income" ? "+" : "")
        return prefix + amount.formatted(.currency(code: currencyCode).locale(locale))
    }
}
