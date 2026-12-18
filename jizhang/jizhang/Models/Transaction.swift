//
//  Transaction.swift
//  jizhang
//
//  Created by Cursor on 2026/1/24.
//

import Foundation
import SwiftData

// MARK: - TransactionType Enum

/// 交易类型
enum TransactionType: String, Codable {
    case expense = "expense"        // 支出
    case income = "income"          // 收入
    case transfer = "transfer"      // 转账
    case adjustment = "adjustment"  // 余额调整
    
    var displayName: String {
        switch self {
        case .expense: return AppLocalization.string("支出")
        case .income: return AppLocalization.string("收入")
        case .transfer: return AppLocalization.string("转账")
        case .adjustment: return AppLocalization.string("调整")
        }
    }
    
    var icon: String {
        switch self {
        case .expense: return "arrow.down.circle.fill"
        case .income: return "arrow.up.circle.fill"
        case .transfer: return "arrow.left.arrow.right.circle.fill"
        case .adjustment: return "slider.horizontal.3"
        }
    }
    
    /// Phosphor 图标名称
    var phosphorIcon: String {
        switch self {
        case .expense: return "arrowCircleDown"
        case .income: return "arrowCircleUp"
        case .transfer: return "arrowsLeftRight"
        case .adjustment: return "slidersHorizontal"
        }
    }
}

// MARK: - Transaction Model

@Model
final class Transaction {
    // MARK: - Properties
    
    /// 唯一标识符 (CloudKit不支持unique约束，但UUID本身保证唯一性)
    var id: UUID = UUID()
    
    /// 金额
    var amount: Decimal = 0
    
    /// 交易日期
    var date: Date = Date()
    
    /// 交易类型
    var type: TransactionType = TransactionType.expense
    
    /// 备注
    var note: String?
    
    /// 商家/收款人
    var payee: String?
    
    /// 图片URL
    var imageURL: String?
    
    /// 创建时间
    var createdAt: Date = Date()
    
    /// 修改时间
    var modifiedAt: Date = Date()
    
    // MARK: - Relationships
    
    /// 所属账本
    var ledger: Ledger?
    
    /// 来源账户(支出/转账)
    var fromAccount: Account?
    
    /// 目标账户(收入/转账)
    var toAccount: Account?
    
    /// 分类
    var category: Category?
    
    /// 标签 (CloudKit要求关系必须为可选，且必须有反向关系)
    @Relationship(inverse: \Tag.transactions)
    var tags: [Tag]?
    
    // MARK: - Initialization
    
    init(
        ledger: Ledger,
        amount: Decimal,
        date: Date = Date(),
        type: TransactionType,
        fromAccount: Account? = nil,
        toAccount: Account? = nil,
        category: Category? = nil,
        note: String? = nil,
        payee: String? = nil
    ) {
        self.id = UUID()
        self.amount = amount
        self.date = date
        self.type = type
        self.note = note
        self.payee = payee
        let timestamp = Date()
        self.createdAt = timestamp
        self.modifiedAt = timestamp
        self.ledger = ledger
        self.fromAccount = fromAccount
        self.toAccount = toAccount
        self.category = category
        self.tags = nil
    }
}

// MARK: - Computed Properties

extension Transaction {
    /// The displayed value uses the currency of the transaction's ledger.
    var displayAmount: String {
        formattedDisplayAmount(
            currencyCode: ledger?.currencyCode ?? primaryAccount?.ledger?.currencyCode ?? AppConstants.defaultCurrencyCode
        )
    }

    func formattedDisplayAmount(currencyCode: String, locale: Locale = .current) -> String {
        let amountString = amount.toCurrencyString(currencyCode: currencyCode, locale: locale)
        switch type {
        case .expense:
            return "-\(amountString)"
        case .income:
            return "+\(amountString)"
        case .transfer, .adjustment:
            return amountString
        }
    }
    
    /// 主要账户(用于显示)
    var primaryAccount: Account? {
        switch type {
        case .expense:
            return fromAccount
        case .income:
            return toAccount ?? fromAccount
        case .transfer:
            return fromAccount
        case .adjustment:
            return toAccount ?? fromAccount
        }
    }
}

// MARK: - Business Logic

extension Transaction {
    /// 更新账户余额
    func updateAccountBalance() {
        switch type {
        case .expense:
            // 支出: 扣减fromAccount
            if let account = fromAccount {
                account.balance -= amount
            }
            
        case .income:
            // 收入: 增加toAccount
            if let account = toAccount ?? fromAccount {
                account.balance += amount
            }
            
        case .transfer:
            // 转账: 扣减fromAccount, 增加toAccount
            if let from = fromAccount {
                from.balance -= amount
            }
            if let to = toAccount {
                to.balance += amount
            }
            
        case .adjustment:
            // 调整: 直接设置toAccount余额
            // 此逻辑在Account.adjustBalance中处理
            break
        }
        
        modifiedAt = Date()
    }
    
    /// 撤销账户余额变更
    func revertAccountBalance() {
        switch type {
        case .expense:
            if let account = fromAccount {
                account.balance += amount
            }
            
        case .income:
            if let account = toAccount ?? fromAccount {
                account.balance -= amount
            }
            
        case .transfer:
            if let from = fromAccount {
                from.balance += amount
            }
            if let to = toAccount {
                to.balance -= amount
            }
            
        case .adjustment:
            break
        }
    }
}
