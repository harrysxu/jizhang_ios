//
//  ComparisonReportView.swift
//  jizhang
//
//  Created by Cursor on 2026/1/27.
//

import SwiftUI
import Charts

/// 对比分析报表视图 - 支持月度环比和年度同比
struct ComparisonReportView: View {
    let expenseComparison: PeriodComparisonData
    let incomeComparison: PeriodComparisonData
    let categoryComparisons: [CategoryComparisonData]
    let comparisonType: ComparisonType
    let reportType: ReportType
    var currencyCode: String = AppConstants.defaultCurrencyCode
    
    @State private var showAllCategories = false
    
    private let defaultDisplayCount = 5
    
    enum ComparisonType {
        case monthOverMonth  // 环比（本月 vs 上月）
        case yearOverYear    // 同比（今年 vs 去年同期）
        
        var currentLabel: String {
            switch self {
            case .monthOverMonth: return AppLocalization.string("本月")
            case .yearOverYear: return AppLocalization.string("今年")
            }
        }
        
        var previousLabel: String {
            switch self {
            case .monthOverMonth: return AppLocalization.string("上月")
            case .yearOverYear: return AppLocalization.string("去年同期")
            }
        }
        
        var title: String {
            switch self {
            case .monthOverMonth: return AppLocalization.string("月度对比")
            case .yearOverYear: return AppLocalization.string("年度同比")
            }
        }
    }
    
    private var currentComparison: PeriodComparisonData {
        reportType == .expense ? expenseComparison : incomeComparison
    }
    
    private var displayedCategories: [CategoryComparisonData] {
        let filtered = categoryComparisons.filter {
            reportType == .expense ? $0.currentAmount > 0 || $0.previousAmount > 0 : $0.currentAmount > 0 || $0.previousAmount > 0
        }
        if showAllCategories {
            return filtered
        }
        return Array(filtered.prefix(defaultDisplayCount))
    }
    
    private var hasMoreCategories: Bool {
        categoryComparisons.count > defaultDisplayCount
    }
    
    var body: some View {
        GlassCard(padding: Spacing.l) {
            VStack(alignment: .leading, spacing: Spacing.l) {
                let title = Text(comparisonType.title).font(.headline)
                ViewThatFits(in: .horizontal) {
                    HStack {
                        title.fixedSize()
                        Spacer(minLength: Spacing.m)
                        trendBadge.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: Spacing.s) {
                        title
                        trendBadge
                    }
                }
                
                // 主要对比卡片
                mainComparisonCard
                
                // 柱状对比图
                comparisonBarChart
                
                // 分类对比列表
                if !categoryComparisons.isEmpty {
                    categoryComparisonList
                }
            }
        }
        .padding(.horizontal, Spacing.l)
    }
    
    // MARK: - 趋势标签
    
    private var trendBadge: some View {
        let isIncrease = currentComparison.isIncrease
        let color = currentComparison.difference == 0 ? Color.brandMuted : trendColor(isIncrease: isIncrease)

        return HStack(spacing: 4) {
            if currentComparison.difference == 0 {
                Text("持平")
            } else if let changeRate = currentComparison.changeRate {
                Image(systemName: isIncrease ? "arrow.up.right" : "arrow.down.right")
                    .font(.caption2)
                Text((abs(changeRate) / 100).formatted(.percent.precision(.fractionLength(1))))
            } else {
                Text("新增")
            }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(color.opacity(0.1))
        )
    }
    
    private func trendColor(isIncrease: Bool) -> Color {
        if reportType == .expense {
            // 支出：增加是不好的（红色），减少是好的（绿色）
            return isIncrease ? .red : .green
        } else {
            // 收入：增加是好的（绿色），减少是不好的（红色）
            return isIncrease ? .green : .red
        }
    }
    
    // MARK: - 主要对比卡片
    
    private var mainComparisonCard: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            comparisonRow(comparisonType.currentLabel, amount: currentComparison.currentAmount,
                          color: reportType == .expense ? .expenseRed : .incomeGreen, identifier: "comparison.currentAmount")
            comparisonRow(comparisonType.previousLabel, amount: currentComparison.previousAmount,
                          color: .brandMuted, identifier: "comparison.previousAmount")
            Divider()
            comparisonRow(AppLocalization.string("差额"), amount: currentComparison.difference,
                          color: currentComparison.difference == 0 ? .brandMuted : trendColor(isIncrease: currentComparison.isIncrease),
                          identifier: "comparison.difference", signed: true)
        }
        .padding(Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: CornerRadius.medium)
                .fill(Color(.secondarySystemBackground))
        )
    }
    
    private func comparisonRow(_ label: String, amount: Decimal, color: Color, identifier: String, signed: Bool = false) -> some View {
        let caption = Text(label).font(.subheadline).foregroundStyle(Color.brandMuted)
        let value = Text((signed && amount > 0 ? "+" : "") + formatAmount(amount))
            .font(.headline)
            .monospacedDigit()
            .foregroundStyle(color)
            .accessibilityIdentifier(identifier)
        return ViewThatFits(in: .horizontal) {
            HStack {
                caption.fixedSize()
                Spacer(minLength: Spacing.m)
                value.fixedSize()
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                caption
                value.lineLimit(1).minimumScaleFactor(0.55)
            }
        }
    }

    // MARK: - 对比柱状图
    
    private var comparisonBarChart: some View {
        Chart {
            BarMark(
                x: .value("周期", comparisonType.currentLabel),
                y: .value("金额", Double(truncating: currentComparison.currentAmount as NSNumber))
            )
            .foregroundStyle(reportType == .expense ? Color.expenseRed : Color.incomeGreen)
            .cornerRadius(6)
            
            BarMark(
                x: .value("周期", comparisonType.previousLabel),
                y: .value("金额", Double(truncating: currentComparison.previousAmount as NSNumber))
            )
            .foregroundStyle(Color.gray.opacity(0.5))
            .cornerRadius(6)
        }
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                if let doubleValue = value.as(Double.self) {
                    AxisValueLabel {
                        Text(formatYAxisValue(doubleValue))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .frame(height: 150)
    }
    
    // MARK: - 分类对比列表
    
    private var categoryComparisonList: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("分类对比")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
            
            ForEach(displayedCategories) { item in
                categoryComparisonRow(item)
            }
            
            // 展开/收起按钮
            if hasMoreCategories {
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        showAllCategories.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Group {
                            if showAllCategories {
                                Text("收起")
                            } else {
                                Text("查看全部 \(categoryComparisons.count) 个分类")
                            }
                        }
                            .font(.caption)
                        
                        Image(systemName: showAllCategories ? "chevron.up" : "chevron.down")
                            .font(.caption)
                    }
                    .foregroundStyle(.blue)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.xs)
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    private func categoryComparisonRow(_ item: CategoryComparisonData) -> some View {
        HStack(spacing: Spacing.s) {
            // 分类颜色指示
            Circle()
                .fill(Color(hex: item.colorHex))
                .frame(width: 8, height: 8)
            
            // 分类名称
            Text(item.categoryName)
                .font(.subheadline)
                .lineLimit(1)
            
            Spacer()
            
            // 当前金额
            Text(formatCompactAmount(item.currentAmount))
                .font(.caption)
                .foregroundStyle(.primary)
                .monospacedDigit()
                .frame(minWidth: 60, alignment: .trailing)
            
            // 变化指示
            HStack(spacing: 2) {
                if item.difference == 0 {
                    Text("持平").font(.caption2)
                } else if let changeRate = item.changeRate {
                    Image(systemName: item.isIncrease ? "arrow.up" : "arrow.down")
                        .font(.caption2)
                    
                    Text((abs(changeRate) / 100).formatted(.percent.precision(.fractionLength(0))))
                        .font(.caption2)
                } else {
                    Text("新增")
                        .font(.caption2)
                }
            }
            .foregroundStyle(item.difference == 0 ? .secondary : trendColor(isIncrease: item.isIncrease))
            .frame(minWidth: 50, alignment: .trailing)
        }
        .padding(.vertical, 4)
    }
    
    // MARK: - 格式化方法
    
    private func formatAmount(_ amount: Decimal) -> String {
        amount.toCurrencyString(currencyCode: currencyCode)
    }
    
    private func formatCompactAmount(_ amount: Decimal) -> String {
        amount.toCurrencyString(currencyCode: currencyCode)
    }
    
    private func formatYAxisValue(_ value: Double) -> String {
        Decimal(value).toCurrencyString(currencyCode: currencyCode)
    }
}

#Preview {
    let expenseComparison = PeriodComparisonData(
        currentAmount: 5680,
        previousAmount: 4920,
        difference: 760,
        changeRate: 15.4
    )
    
    let incomeComparison = PeriodComparisonData(
        currentAmount: 12000,
        previousAmount: 10000,
        difference: 2000,
        changeRate: 20.0
    )
    
    let categoryComparisons = [
        CategoryComparisonData(categoryId: UUID(), categoryName: "餐饮", colorHex: "#FF6B6B", currentAmount: 1800, previousAmount: 1500, difference: 300, changeRate: 20),
        CategoryComparisonData(categoryId: UUID(), categoryName: "交通", colorHex: "#4ECDC4", currentAmount: 600, previousAmount: 800, difference: -200, changeRate: -25),
        CategoryComparisonData(categoryId: UUID(), categoryName: "购物", colorHex: "#95E1D3", currentAmount: 1200, previousAmount: 1000, difference: 200, changeRate: 20),
        CategoryComparisonData(categoryId: UUID(), categoryName: "娱乐", colorHex: "#AA96DA", currentAmount: 500, previousAmount: 400, difference: 100, changeRate: 25)
    ]
    
    return ScrollView {
        VStack(spacing: 20) {
            ComparisonReportView(
                expenseComparison: expenseComparison,
                incomeComparison: incomeComparison,
                categoryComparisons: categoryComparisons,
                comparisonType: .monthOverMonth,
                reportType: .expense
            )
            
            ComparisonReportView(
                expenseComparison: expenseComparison,
                incomeComparison: incomeComparison,
                categoryComparisons: categoryComparisons,
                comparisonType: .yearOverYear,
                reportType: .income
            )
        }
        .padding(.vertical)
    }
    .background(Color(.systemGroupedBackground))
}
