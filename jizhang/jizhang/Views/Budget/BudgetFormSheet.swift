//
//  BudgetFormSheet.swift
//  jizhang
//
//  Created by Cursor on 2026/1/24.
//

import SwiftUI
import SwiftData

struct BudgetFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    
    @Query private var categories: [Category]
    
    let budget: Budget?
    let viewModel: BudgetViewModel
    
    @State private var selectedCategory: Category?
    @State private var amount: String = ""
    @State private var selectedPeriod: BudgetPeriod = .monthly
    @State private var startDate: Date = Date()
    @State private var endDate: Date = Date()
    @State private var enableRollover: Bool = false
    @State private var showError: Bool = false
    @State private var errorMessage: String = ""
    
    private var isEditMode: Bool {
        budget != nil
    }
    
    private var title: String {
        isEditMode ? "编辑预算" : "创建预算"
    }
    
    private var currentLedger: Ledger? {
        budget?.ledger ?? appState.currentLedger
    }

    private var currencyCode: String {
        currentLedger?.currencyCode ?? AppConstants.defaultCurrencyCode
    }

    private var currencySymbol: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        return formatter.currencySymbol ?? currencyCode
    }
    
    // 只显示一级分类且为支出类型
    private var expenseParentCategories: [Category] {
        guard let currentLedger else { return [] }
        return categories.filter {
            $0.ledger?.id == currentLedger.id &&
            $0.type == .expense &&
            $0.parent == nil
        }
    }
    
    private var enteredBudget: Decimal? {
        AmountEntry.budget(amount, existing: budget?.amount, currencyCode: currencyCode)
    }

    private var isValid: Bool {
        guard selectedCategory != nil,
              let amountValue = enteredBudget,
              amountValue > 0,
              selectedPeriod != .custom || endDate > startDate else {
            return false
        }
        return true
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // 自定义导航栏
            SheetNavigationBar(
                title: title,
                confirmText: "保存",
                confirmDisabled: !isValid
            ) {
                saveBudget()
            }
            
            Form {
                // 分类选择
                Section("选择分类") {
                    Picker("分类", selection: $selectedCategory) {
                        Text("请选择").tag(nil as Category?)
                        ForEach(expenseParentCategories) { category in
                            Label {
                                Text(category.name)
                            } icon: {
                                PhosphorIcon.icon(named: category.iconName, weight: .fill)
                                    .frame(width: 20, height: 20)
                                    .foregroundStyle(Color(hex: category.colorHex))
                            }
                            .tag(category as Category?)
                        }
                    }
                }
                
                // 预算金额
                Section("预算金额") {
                    HStack {
                        Text(currencySymbol)
                            .foregroundStyle(.secondary)
                        TextField("0", text: $amount)
                            .accessibilityLabel("预算金额")
                            .accessibilityIdentifier("budget.amount")
                            .keyboardType(currencyCode == "JPY" ? .numberPad : .decimalPad)
                            .monospacedDigit()
                    }
                    if !amount.isEmpty && enteredBudget == nil {
                        Text("请输入有效的预算金额。")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
                
                // 预算周期
                Section("预算周期") {
                    Picker("周期", selection: $selectedPeriod) {
                        Text(BudgetPeriod.monthly.displayName).tag(BudgetPeriod.monthly)
                        Text(BudgetPeriod.yearly.displayName).tag(BudgetPeriod.yearly)
                        Text(BudgetPeriod.custom.displayName).tag(BudgetPeriod.custom)
                    }
                    .pickerStyle(.segmented)
                    
                    DatePicker("开始日期", selection: $startDate, displayedComponents: .date)

                    
                    if selectedPeriod == .custom {
                        DatePicker("结束日期", selection: $endDate, displayedComponents: .date)

                    } else {
                        HStack {
                            Text("结束日期")
                            Spacer()
                            Text(calculateEndDate().formatted(.dateTime.year().month().day()))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                
                // 结转设置
                Section {
                    Toggle("启用结转", isOn: $enableRollover)
                        .disabled(!appState.subscriptionManager.subscriptionStatus.isPremium)
                } footer: {
                    if appState.subscriptionManager.subscriptionStatus.isPremium {
                        Text("启用后，预算周期结束时会将剩余金额结转到下一周期")
                    } else {
                        Text("预算结转属于会员高级能力")
                    }
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .alert("错误", isPresented: $showError) {
            Button("确定", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .onAppear {
            loadBudget()
        }
    }
    
    private func loadBudget() {
        if let budget = budget {
            selectedCategory = budget.category
            amount = AmountEntry.editableText(budget.amount)
            selectedPeriod = budget.period
            startDate = budget.startDate
            endDate = budget.endDate
            enableRollover = budget.enableRollover
        } else {
            // 默认值:本月1号
            let calendar = Calendar.current
            startDate = calendar.date(from: calendar.dateComponents([.year, .month], from: Date())) ?? Date()
        }
    }
    
    private func calculateEndDate() -> Date {
        let calendar = Calendar.current
        switch selectedPeriod {
        case .monthly:
            return calendar.date(byAdding: .month, value: 1, to: startDate) ?? startDate
        case .yearly:
            return calendar.date(byAdding: .year, value: 1, to: startDate) ?? startDate
        case .custom:
            return endDate
        }
    }
    
    private func saveBudget() {
        guard let category = selectedCategory,
              let amountValue = enteredBudget,
              let ledger = currentLedger else {
            errorMessage = AppLocalization.string("请完整填写所有信息")
            showError = true
            return
        }
        
        do {
            if let budget = budget {
                // 更新现有预算
                try viewModel.updateBudget(
                    budget,
                    amount: amountValue,
                    period: selectedPeriod,
                    startDate: startDate,
                    endDate: endDate,
                    enableRollover: enableRollover && appState.subscriptionManager.subscriptionStatus.isPremium
                )
            } else {
                // 创建新预算
                try viewModel.createBudget(
                    ledger: ledger,
                    category: category,
                    amount: amountValue,
                    period: selectedPeriod,
                    startDate: startDate,
                    endDate: endDate,
                    canCreateAdditionalBudget: appState.subscriptionManager.subscriptionStatus.isPremium,
                    enableRollover: enableRollover && appState.subscriptionManager.subscriptionStatus.isPremium
                )
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}

#Preview {
    BudgetFormSheet(budget: nil, viewModel: BudgetViewModel(modelContext: ModelContext(try! ModelContainer(for: Budget.self))))
        .modelContainer(for: [Budget.self, Category.self, Ledger.self])
}
