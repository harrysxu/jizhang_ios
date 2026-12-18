//
//  SmallWidgetView.swift
//  jizhangWidget
//
//  Created by Cursor on 2026/1/24.
//

import SwiftUI
import WidgetKit

/// Small Widget视图 - 今日支出快览
struct SmallWidgetView: View {
    let data: WidgetData
    
    /// 预算状态颜色
    private var statusColor: Color {
        guard data.hasBudget else { return .secondary }
        let percentage = data.budgetUsagePercentage
        if percentage < 0.8 {
            return .green
        } else if percentage < 1.0 {
            return .orange
        } else {
            return .red
        }
    }
    
    /// 预算状态图标
    private var statusIcon: String {
        guard data.hasBudget else { return "gauge.with.dots.needle.33percent" }
        let percentage = data.budgetUsagePercentage
        if percentage < 0.8 {
            return "checkmark.circle.fill"
        } else if percentage < 1.0 {
            return "exclamationmark.triangle.fill"
        } else {
            return "xmark.circle.fill"
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 顶部标题
            HStack {
                Text("今日支出")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                Spacer()
                
                Image(systemName: statusIcon)
                    .font(.caption)
                    .foregroundStyle(statusColor)
            }
            
            Spacer()
            
            // 金额显示
            VStack(alignment: .leading, spacing: 4) {
                Text(formattedAmount(data.todayExpense))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                
                Group {
                    if data.hasBudget {
                        Text("安全日均 \(formattedAmount(data.todayBudget))")
                    } else {
                        Text("未设预算")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            }

            Spacer()
            
            if data.hasBudget {
                VStack(alignment: .leading, spacing: 3) {
                    Text("预算已用 \(data.budgetPercentText)")
                        .font(.caption2)
                        .foregroundStyle(statusColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    ProgressView(value: data.budgetProgress)
                        .tint(statusColor)
                }
            }
        }
        .padding()
        .containerBackground(for: .widget) {
            Color.clear
        }
    }
    
    // MARK: - Helper Methods
    
    /// 格式化金额
    private func formattedAmount(_ amount: Decimal) -> String {
        amount.toCurrencyString(currencyCode: data.currencyCode)
    }
}

// MARK: - Preview

#Preview(as: .systemSmall) {
    jizhangWidget()
} timeline: {
    WidgetEntry(
        date: Date(),
        data: WidgetData(
            todayExpense: 156.50,
            todayIncome: 0,
            monthExpense: 3245.50,
            monthIncome: 8900.00,
            todayBudget: 200.00,
            monthBudget: 6000.00,
            budgetUsagePercentage: 0.78,
            recentTransactions: [],
            lastUpdateTime: Date(),
            ledgerName: WidgetLocalization.string("我的账本")
        )
    )
    
    WidgetEntry(
        date: Date(),
        data: WidgetData(
            todayExpense: 256.00,
            todayIncome: 0,
            monthExpense: 3245.50,
            monthIncome: 8900.00,
            todayBudget: 200.00,
            monthBudget: 6000.00,
            budgetUsagePercentage: 1.28,
            recentTransactions: [],
            lastUpdateTime: Date(),
            ledgerName: WidgetLocalization.string("我的账本")
        )
    )
}
