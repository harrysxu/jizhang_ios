//
//  ReportView.swift
//  jizhang
//
//  Created by Cursor on 2026/1/24.
//

import SwiftUI
import SwiftData

/// 报表Tab类型
enum ReportTab: String, CaseIterable {
    case overview = "总览"
    case comparison = "对比"
    case trend = "趋势"
    case account = "账户"

    var displayName: String {
        AppLocalization.string(rawValue)
    }
}

struct ReportView: View {
    @Environment(\.modelContext) private var modelContext
    
    var body: some View {
        ReportContentView(modelContext: modelContext)
    }
}

private struct ReportContentView: View {
    let modelContext: ModelContext
    @Environment(AppState.self) private var appState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @StateObject private var viewModel: ReportViewModel
    
    @Query private var transactions: [Transaction]
    @Query private var accounts: [Account]
    
    // 周期选择器状态
    @State private var selectedPeriod: ReportPeriod = .month
    @State private var selectedDate = Date()
    
    // 报表Tab选择
    @State private var selectedTab: ReportTab = .overview
    
    // 对比类型选择
    @State private var comparisonType: ComparisonReportView.ComparisonType = .monthOverMonth
    
    // 订阅相关
    private enum Upgrade: Int, Identifiable {
        case standard, monthlyComparison
        var id: Int { rawValue }
    }

    @State private var upgrade: Upgrade?
    
    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        _viewModel = StateObject(wrappedValue: ReportViewModel(modelContext: modelContext))
    }
    
    /// 检查Tab是否需要高级权限
    private func isPremiumTab(_ tab: ReportTab) -> Bool {
        switch tab {
        case .overview:
            return false
        case .comparison:
            return true
        case .trend:
            return true
        case .account:
            return true
        }
    }
    
    /// 获取Tab对应的高级功能
    private func premiumFeature(for tab: ReportTab) -> PremiumFeature? {
        switch tab {
        case .overview:
            return nil
        case .comparison:
            return .comparisonReport
        case .trend:
            return .trendReport
        case .account:
            return .accountStatistics
        }
    }
    
    /// 检查是否有权限访问指定Tab
    private func hasAccessToTab(_ tab: ReportTab) -> Bool {
        guard let feature = premiumFeature(for: tab) else { return true }
        return appState.subscriptionManager.hasAccess(to: feature)
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 自定义导航栏 - 无胶囊背景
                CustomNavigationBar(title: "洞察") {
                    // 导出按钮 - 高级功能
                    Button {
                        if appState.subscriptionManager.hasAccess(to: .exportData) {
                            exportReportCSV()
                        } else {
                            HapticManager.light()
                            upgrade = .standard
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "square.and.arrow.up")
                            if !appState.subscriptionManager.hasAccess(to: .exportData) {
                                Image(systemName: "crown.fill")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Color.brandInk)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .accessibilityLabel("导出洞察，高级功能")
                }
                
                // 报表Tab选择器
                reportTabPicker
                
                ScrollView {
                    VStack(spacing: Spacing.m) {
                        // 周期选择器 (按周/按月/按年) - 仅在总览和对比Tab显示
                        if selectedTab == .overview || selectedTab == .comparison || selectedTab == .account {
                            ReportPeriodPicker(selectedPeriod: $selectedPeriod, selectedDate: $selectedDate)
                                .onChange(of: selectedDate) { oldValue, newValue in
                                    loadData()
                                }
                                .onChange(of: selectedPeriod) { oldValue, newValue in
                                    loadData()
                                }
                                .padding(.top, Spacing.s)
                        }
                        
                        if viewModel.isLoading {
                            ProgressView()
                                .padding(.vertical, 50)
                        } else {
                            // 根据选中的Tab显示不同内容
                            switch selectedTab {
                            case .overview:
                                overviewContent
                            case .comparison:
                                comparisonContent
                            case .trend:
                                trendContent
                            case .account:
                                accountContent
                            }
                        }
                    }
                    .padding(.bottom, Layout.tabBarBottomPadding)
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                loadData()
            }
            .onChange(of: appState.currentLedger) { oldValue, newValue in
                // 账本切换时重新加载数据
                loadData()
            }
            .onChange(of: appState.subscriptionManager.hasPremiumAccess) { _, active in
                if !active { selectedTab = .overview }
            }
            .sheet(item: $upgrade) { source in
                switch source {
                case .standard:
                    SubscriptionView()
                case .monthlyComparison:
                    SubscriptionView {
                        guard hasAccessToTab(.comparison) else { return }
                        selectedPeriod = .month
                        comparisonType = .monthOverMonth
                        selectedTab = .comparison
                    }
                }
            }
        }
    }
    
    // MARK: - Tab选择器
    
    private var reportTabPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.s) {
                ForEach(ReportTab.allCases, id: \.self) { tab in
                    let needsPremium = isPremiumTab(tab) && !hasAccessToTab(tab)
                    
                    Button {
                        if !hasAccessToTab(tab) {
                            // 无权限，显示订阅页面
                            HapticManager.light()
                            upgrade = tab == .comparison ? .monthlyComparison : .standard
                        } else {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                selectedTab = tab
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(tab.displayName)
                                .font(.subheadline)
                                .fontWeight(selectedTab == tab ? .semibold : .regular)
                            
                            // 显示高级功能徽章
                            if needsPremium {
                                Image(systemName: "crown.fill")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Color.brandInk)
                                    .accessibilityHidden(true)
                            }
                        }
                        .foregroundStyle(selectedTab == tab ? .white : .primary)
                        .padding(.horizontal, Spacing.m)
                        .padding(.vertical, Spacing.s)
                        .background(
                            Capsule()
                                .fill(selectedTab == tab ? Color.primaryBlue : Color(.secondarySystemBackground))
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selectedTab == tab ? .isSelected : [])
                }
            }
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.s)
        }
        .background(Color(.systemBackground))
    }
    
    // MARK: - 总览内容
    
    private var overviewContent: some View {
        VStack(spacing: Spacing.m) {
            insightConclusion

            if viewModel.totalIncome != 0 || viewModel.totalExpense != 0 {
                // 汇总卡片
                summaryCard

                // 报表类型选择器
                Picker("报表类型", selection: Binding(
                    get: { viewModel.reportType },
                    set: { viewModel.reportType = $0; loadData() }
                )) {
                    Text("支出").tag(ReportType.expense)
                    Text("收入").tag(ReportType.income)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Spacing.m)

                // 收支趋势图
                IncomeExpenseChartView(data: viewModel.dailyData, reportType: viewModel.reportType, period: selectedPeriod, currencyCode: currencyCode)
                    .padding(.horizontal, Spacing.m)

                if !viewModel.categoryData.isEmpty {
                    CategoryPieChartView(data: viewModel.categoryData, reportType: viewModel.reportType, currencyCode: currencyCode)
                        .padding(.horizontal, Spacing.m)

                    TopRankingView(data: viewModel.topRanking, reportType: viewModel.reportType, currencyCode: currencyCode)
                        .padding(.horizontal, Spacing.m)
                }
            } else {
                Image(systemName: "chart.bar")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                    .padding(.top, Spacing.xxl)
                Text("记下收入或支出后，可在这里查看趋势。")
                    .font(.body)
                    .foregroundStyle(Color.brandMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.l)
            }
        }
    }

    private var insightConclusion: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("本期结论")
                .font(.headline)
            Text(conclusionText)
                .font(.title3.weight(.semibold))
                .foregroundStyle(viewModel.totalIncome - viewModel.totalExpense >= 0
                                 ? Color.brandEmerald : Color.brandCoral)
            NavigationLink {
                BudgetView()
            } label: {
                Label("查看预算", systemImage: "chevron.right")
                    .font(.subheadline.weight(.semibold))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.m)
        .accessibilityElement(children: .combine)
    }

    private var conclusionText: String {
        let net = viewModel.totalIncome - viewModel.totalExpense
        if viewModel.totalIncome == 0 && viewModel.totalExpense == 0 {
            return AppLocalization.string("本期暂无可分析的流水")
        }
        if net == 0 { return AppLocalization.string("本期收支平衡") }
        if net > 0 {
            return AppLocalization.format("收入覆盖支出，结余 %@", net.formatAmount(currencyCode: currencyCode))
        }
        return AppLocalization.format("支出高于收入 %@", abs(net).formatAmount(currencyCode: currencyCode))
    }
    
    // MARK: - 对比分析内容
    
    private var comparisonContent: some View {
        VStack(spacing: Spacing.m) {
            // 对比类型选择
            Picker("对比类型", selection: $comparisonType) {
                Text("月度对比").tag(ComparisonReportView.ComparisonType.monthOverMonth)
                Text("年度同比").tag(ComparisonReportView.ComparisonType.yearOverYear)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, Spacing.m)
            
            // 报表类型选择器
            Picker("报表类型", selection: Binding(
                get: { viewModel.reportType },
                set: { viewModel.reportType = $0; loadData() }
            )) {
                Text("支出").tag(ReportType.expense)
                Text("收入").tag(ReportType.income)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, Spacing.m)
            
            // 对比报表
            if let momExpense = viewModel.monthOverMonthExpense,
               let momIncome = viewModel.monthOverMonthIncome,
               let yoyExpense = viewModel.yearOverYearExpense,
               let yoyIncome = viewModel.yearOverYearIncome {
                
                ComparisonReportView(
                    expenseComparison: comparisonType == .monthOverMonth ? momExpense : yoyExpense,
                    incomeComparison: comparisonType == .monthOverMonth ? momIncome : yoyIncome,
                    categoryComparisons: comparisonType == .monthOverMonth ? viewModel.monthCategoryComparisons : viewModel.yearCategoryComparisons,
                    comparisonType: comparisonType,
                    reportType: viewModel.reportType,
                    currencyCode: currencyCode
                )
            } else {
                emptyComparisonView
            }
        }
    }
    
    private var emptyComparisonView: some View {
        VStack(spacing: Spacing.m) {
            Image(systemName: "chart.bar.doc.horizontal")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            
            Text("暂无对比数据")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            Text("需要至少两个周期的数据才能进行对比分析")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 50)
    }
    
    // MARK: - 趋势内容
    
    private var trendContent: some View {
        VStack(spacing: Spacing.m) {
            // 净资产趋势图
            NetAssetTrendView(
                data: viewModel.monthlyAssetTrend,
                selectedRange: viewModel.assetTrendRange,
                onRangeChange: { newRange in
                    viewModel.updateAssetTrendRange(
                        newRange,
                        accounts: filteredAccounts,
                        transactions: filteredTransactions
                    )
                },
                currencyCode: currencyCode
            )
            .padding(.top, Spacing.m)
        }
    }
    
    // MARK: - 账户统计内容
    
    private var accountContent: some View {
        VStack(spacing: Spacing.m) {
            // 账户统计
            AccountStatisticsView(data: viewModel.accountStatistics, currencyCode: currencyCode)
        }
    }
    
    // MARK: - 过滤后的数据
    
    private var filteredTransactions: [Transaction] {
        if let currentLedger = appState.currentLedger {
            return transactions.filter { $0.ledger?.id == currentLedger.id }
        }
        return []
    }
    
    private var filteredAccounts: [Account] {
        if let currentLedger = appState.currentLedger {
            return accounts.filter { $0.ledger?.id == currentLedger.id }
        }
        return []
    }

    private var currencyCode: String {
        appState.currentLedger?.currencyCode ?? AppConstants.defaultCurrencyCode
    }
    
    // MARK: - 汇总卡片
    
    private var summaryCard: some View {
        GlassCard(padding: Spacing.l) {
            if dynamicTypeSize.isAccessibilitySize || [viewModel.totalIncome, viewModel.totalExpense, viewModel.netAmount]
                .contains(where: { formatSummaryAmount($0).count > 9 }) {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    accessibleSummaryMetric(
                        title: "收入",
                        icon: "arrow.up",
                        amount: viewModel.totalIncome,
                        color: Color.incomeGreen
                    )
                    Divider()
                    accessibleSummaryMetric(
                        title: "支出",
                        icon: "arrow.down",
                        amount: viewModel.totalExpense,
                        color: Color.expenseRed
                    )
                    Divider()
                    accessibleSummaryMetric(
                        title: "结余",
                        icon: viewModel.netAmount == 0 ? "equal" : (viewModel.netAmount > 0 ? "arrow.up" : "arrow.down"),
                        amount: viewModel.netAmount,
                        color: viewModel.netAmount >= 0 ? Color.incomeGreen : Color.expenseRed
                    )
                }
            } else {
                HStack(spacing: 0) {
                // 收入
                VStack(spacing: Spacing.s) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up")
                            .font(.caption2)
                    Text("收入")
                        .font(.caption)
                    }
                    .foregroundStyle(.primary)
                    
                    Text(formatSummaryAmount(viewModel.totalIncome))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.incomeGreen)
                        .monospacedDigit()
                        .fixedSize()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("收入 \(formatSummaryAmount(viewModel.totalIncome))")
                
                Divider()
                    .frame(height: 50)
                
                // 支出
                VStack(spacing: Spacing.s) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down")
                            .font(.caption2)
                        Text("支出")
                            .font(.caption)
                    }
                    .foregroundStyle(.primary)
                    
                    Text(formatSummaryAmount(viewModel.totalExpense))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.expenseRed)
                        .monospacedDigit()
                        .fixedSize()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("支出 \(formatSummaryAmount(viewModel.totalExpense))")
                
                Divider()
                    .frame(height: 50)
                
                // 结余
                VStack(spacing: Spacing.s) {
                    Text("结余")
                        .font(.caption)
                        .foregroundStyle(.primary)
                    
                    HStack(spacing: 2) {
                        Text(formatSummaryAmount(viewModel.netAmount))
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(viewModel.netAmount >= 0 ? Color.incomeGreen : Color.expenseRed)
                            .monospacedDigit()
                            .fixedSize()
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                        
                        Image(systemName: viewModel.netAmount == 0 ? "equal" : (viewModel.netAmount > 0 ? "arrow.up" : "arrow.down"))
                            .font(.caption2)
                            .foregroundStyle(viewModel.netAmount >= 0 ? Color.incomeGreen : Color.expenseRed)
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("结余 \(formatSummaryAmount(viewModel.netAmount))")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Spacing.l)
    }

    private func accessibleSummaryMetric(
        title: String,
        icon: String,
        amount: Decimal,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Label(AppLocalization.string(title), systemImage: icon)
                .font(.headline)
                .foregroundStyle(.primary)
            Text(formatSummaryAmount(amount))
                .font(.title3.weight(.semibold))
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(AppLocalization.string(title)) \(formatSummaryAmount(amount))")
    }
    
    // 格式化汇总卡片金额
    private func formatSummaryAmount(_ amount: Decimal) -> String {
        amount.formatSummaryAmount(currencyCode: currencyCode)
    }
    
    // 计算当前选中周期的日期范围
    private var periodDateRange: (start: Date, end: Date) {
        selectedPeriod.range(containing: selectedDate)
    }

    private func loadData() {
        // 获取周期日期范围
        let range = periodDateRange
        
        // 设置viewModel的日期范围为自定义模式
        viewModel.selectedRange = .custom
        viewModel.customStartDate = range.start
        viewModel.customEndDate = range.end
        
        viewModel.loadData(transactions: filteredTransactions, accounts: filteredAccounts)
    }
    
    /// 导出统计报表CSV
    private func exportReportCSV() {
        let range = periodDateRange
        
        // 生成文件名
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyyMMdd"
        let startStr = dateFormatter.string(from: range.start)
        let endStr = dateFormatter.string(from: range.end)
        let ledgerName = appState.currentLedger?.name ?? AppLocalization.string("全部")
        let fileName = "\(AppLocalization.string("统计报表"))_\(ledgerName)_\(startStr)-\(endStr).csv"
        
        if let url = CSVExporter.exportReportToFile(
            totalIncome: viewModel.totalIncome,
            totalExpense: viewModel.totalExpense,
            netAmount: viewModel.netAmount,
            categoryData: viewModel.categoryData,
            reportType: viewModel.reportType,
            startDate: range.start,
            endDate: range.end,
            fileName: fileName
        ) {
            ShareUtils.share(url: url)
        }
    }
}

#Preview {
    ReportView()
        .modelContainer(for: [Transaction.self, Account.self])
}
