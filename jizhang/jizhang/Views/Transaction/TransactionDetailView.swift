//
//  TransactionDetailView.swift
//  jizhang
//
//  Created by Cursor on 2026/1/24.
//

import SwiftUI
import SwiftData

/// 编辑交易Sheet
struct EditTransactionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    
    let transaction: Transaction
    @State private var viewModel = AddTransactionViewModel()
    @FocusState private var isAmountFocused: Bool
    @State private var invalidAmount = false
    
    var body: some View {
        VStack(spacing: 0) {
            // 自定义导航栏
            SimpleCancelNavigationBar(title: "编辑交易")
            
            ScrollView {
                // 类型切换
                TransactionTypeSegment(selectedType: $viewModel.type)
                    .padding(.top, Spacing.m)
                    .disabled(true) // 编辑时不允许修改类型

                // 金额输入 - 使用系统键盘
                AmountInputField(
                    amount: $viewModel.amount,
                    isFocused: $isAmountFocused,
                    invalidInput: $invalidAmount,
                    currencyCode: transaction.ledger?.currencyCode ?? appState.currentLedger?.currencyCode ?? AppConstants.defaultCurrencyCode
                )
                .padding(.vertical, Spacing.l)

                Divider()
                    .padding(.vertical, Spacing.s)

                // 选择区域 - 占据更多空间
                EditSelectionArea(viewModel: viewModel)
                    .padding(.horizontal, Spacing.m)

            }
            .scrollDismissesKeyboard(.interactively)
            
            // 底部确认按钮
            Button(action: {
                Task {
                    do {
                        try await updateTransaction()
                        dismiss()
                    } catch {
                        // 错误已在viewModel中处理
                    }
                }
            }) {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                    Text("确认修改")
                        .font(.headline)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 50)
                .background(
                    RoundedRectangle(cornerRadius: CornerRadius.medium)
                        .fill(viewModel.isValid && !invalidAmount ? Color.primaryBlue : Color.gray.opacity(0.5))
                )
            }
            .disabled(invalidAmount || !viewModel.isValid)
            .buttonStyle(ScaleButtonStyle())
            .padding(.horizontal, Spacing.m)
            .padding(.bottom, Spacing.m)
        }
        .background(Color(.systemBackground))
        .onAppear {
            viewModel.configure(modelContext: modelContext, appState: appState)
            loadTransactionData()
        }
        .alert("错误", isPresented: $viewModel.showErrorAlert) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
    
    private func loadTransactionData() {
        viewModel.type = transaction.type
        viewModel.amount = transaction.amount
        viewModel.date = transaction.date
        viewModel.selectedAccount = TransactionAccountResolver.primaryAccount(for: transaction)
        viewModel.selectedToAccount = transaction.toAccount
        viewModel.selectedCategory = transaction.category
        viewModel.note = transaction.note ?? ""
    }
    
    private func updateTransaction() async throws {
        guard let ledger = appState.currentLedger,
              let selectedAccount = viewModel.selectedAccount,
              let transactionService = appState.transactionService else {
            throw TransactionError.missingDependencies
        }
        
        // 验证
        if let error = viewModel.validationError {
            viewModel.errorMessage = error
            viewModel.showErrorAlert = true
            throw TransactionError.validationFailed(error)
        }
        
        let draft = TransactionDraft(
            ledgerID: ledger.id,
            type: viewModel.type,
            amount: viewModel.amount,
            date: viewModel.date,
            primaryAccountID: selectedAccount.id,
            destinationAccountID: viewModel.selectedToAccount?.id,
            categoryID: viewModel.selectedCategory?.id,
            tagIDs: Array(viewModel.selectedTags).map(\.id),
            note: viewModel.note.isEmpty ? nil : viewModel.note,
            payee: transaction.payee
        )
        _ = try transactionService.update(id: transaction.id, with: draft)
        
        // 触发震动反馈
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
}

// MARK: - Edit Selection Area

private struct EditSelectionArea: View {
    @Bindable var viewModel: AddTransactionViewModel
    
    var body: some View {
        VStack(spacing: Spacing.m) {
            // 第一行：账户和分类
            TransactionFieldRow {
                // 账户
                TransactionSelectionCard(
                    icon: "creditcard.fill",
                    iconColor: .blue,
                    title: "账户",
                    value: viewModel.selectedAccount?.name ?? AppLocalization.string("请选择"),
                    showArrow: true
                ) {
                    viewModel.showAccountPicker = true
                }
                .frame(maxWidth: .infinity)
                
                // 分类
                TransactionSelectionCard(
                    icon: "folder.fill",
                    categoryIcon: viewModel.selectedCategory?.iconName,
                    iconColor: viewModel.selectedCategory.map { Color(hex: $0.colorHex) } ?? .orange,
                    title: "分类",
                    value: viewModel.displayCategory,
                    showArrow: true
                ) {
                    viewModel.showCategoryPicker = true
                }
                .frame(maxWidth: .infinity)
            }
            
            // 第二行：日期和备注
            TransactionFieldRow {
                // 日期
                TransactionSelectionCard(
                    icon: "calendar",
                    iconColor: .purple,
                    title: "日期",
                    value: viewModel.date.smartDescription,
                    showArrow: true
                ) {
                    viewModel.showDatePicker = true
                }
                .frame(maxWidth: .infinity)
                
                // 备注
                TransactionSelectionCard(
                    icon: "note.text",
                    iconColor: .gray,
                    title: "备注",
                    value: viewModel.note.isEmpty ? AppLocalization.string("添加备注") : viewModel.note,
                    showArrow: true,
                    valueLineLimit: 2
                ) {
                    viewModel.showNotePicker = true
                }
                .frame(maxWidth: .infinity)
            }
        }
        .sheet(isPresented: $viewModel.showAccountPicker) {
            AccountPickerSheet(selectedAccount: $viewModel.selectedAccount)
        }
        .sheet(isPresented: $viewModel.showCategoryPicker) {
            CategoryGridPicker(
                type: viewModel.type,
                selectedCategory: $viewModel.selectedCategory
            )
        }
        .sheet(isPresented: $viewModel.showDatePicker) {
            QuickDatePicker(selectedDate: $viewModel.date)
        }
        .sheet(isPresented: $viewModel.showNotePicker) {
            NoteInputSheet(note: $viewModel.note)
        }
    }
}

/// 交易详情视图
struct TransactionDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    
    let transaction: Transaction
    
    @State private var showEditSheet = false
    @State private var showDeleteAlert = false
    @State private var showOperationError = false
    @State private var operationErrorMessage = ""
    
    var body: some View {
        List {
            // 交易信息
            Section {
                DetailRow(label: "类型", value: transaction.type.displayName)

                DetailRow(
                    label: "金额",
                    value: transaction.amount.formatted(.currency(code: transaction.ledger?.currencyCode ?? AppConstants.defaultCurrencyCode)),
                    valueColor: transaction.type == .expense ? .expenseRed : .incomeGreen
                )

                if let account = transaction.fromAccount {
                    DetailRow(label: "账户", value: account.name)
                }

                if let toAccount = transaction.toAccount {
                    DetailRow(label: "转入账户", value: toAccount.name)
                }

                if let category = transaction.category {
                    let categoryName = category.parent != nil ? "\(category.parent!.name) - \(category.name)" : category.name
                    DetailRow(label: "分类", value: categoryName)
                }

                DetailRow(
                    label: "日期",
                    value: transaction.date.toLocalizedDateTimeString
                )
            }

            // 标签
            if !(transaction.tags ?? []).isEmpty {
                Section("标签") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Spacing.s) {
                            ForEach(transaction.tags ?? []) { tag in
                                TagBadge(tag: tag)
                            }
                        }
                    }
                }
            }

            // 备注
            if let note = transaction.note, !note.isEmpty {
                Section("备注") {
                    Text(note)
                        .font(.body)
                }
            }

            // 操作
            Section {
                Button {
                    repeatTransaction()
                } label: {
                    Label("重复一笔", systemImage: "plus.square.on.square")
                }

                Button(role: .destructive) {
                    showDeleteAlert = true
                } label: {
                    HStack {
                        Spacer()
                        Text("删除交易")
                        Spacer()
                    }
                }
            }
        }
        .contentMargins(.bottom, Layout.tabBarBottomPadding, for: .scrollContent)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("交易详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("编辑") {
                    showEditSheet = true
                }
            }
        }
        .alert("确认删除", isPresented: $showDeleteAlert) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                deleteTransaction()
            }
        } message: {
            Text("删除后将恢复账户余额，5 秒内可撤销")
        }
        .sheet(isPresented: $showEditSheet) {
            EditTransactionSheet(transaction: transaction)
        }
        .alert("操作结果", isPresented: $showOperationError) {
            Button("好", role: .cancel) {}
        } message: {
            Text(operationErrorMessage)
        }
    }
    
    // MARK: - Methods
    
    private func deleteTransaction() {
        guard let transactionService = appState.transactionService else { return }
        do {
            appState.offerUndo(try transactionService.delete(id: transaction.id))
            dismiss()
        } catch {
            operationErrorMessage = AppLocalization.format("未能删除，账目没有变化。\n%@", error.localizedDescription)
            showOperationError = true
        }
    }

    private func repeatTransaction() {
        guard let service = appState.transactionService,
              let ledgerID = transaction.ledger?.id,
              let accountID = transaction.primaryAccount?.id else { return }
        do {
            _ = try service.create(TransactionDraft(
                ledgerID: ledgerID,
                type: transaction.type,
                amount: transaction.amount,
                date: Date(),
                primaryAccountID: accountID,
                destinationAccountID: transaction.type == .transfer ? transaction.toAccount?.id : nil,
                categoryID: transaction.category?.id,
                tagIDs: (transaction.tags ?? []).map(\.id),
                note: transaction.note,
                payee: transaction.payee
            ))
            operationErrorMessage = "已重复添加一笔流水"
            showOperationError = true
        } catch {
            operationErrorMessage = AppLocalization.format("未能重复添加，账目没有变化。\n%@", error.localizedDescription)
            showOperationError = true
        }
    }
}

// MARK: - Detail Row

private struct DetailRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let label: LocalizedStringKey
    let value: String
    var valueColor: Color = .primary

    var body: some View {
        let title = Text(label).foregroundStyle(.secondary)
        let content = Text(value).foregroundStyle(valueColor).fontWeight(.medium)
        ViewThatFits(in: .horizontal) {
            if !dynamicTypeSize.isAccessibilitySize {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                    title.fixedSize()
                    Spacer(minLength: 0)
                    content.fixedSize()
                }
            }

            VStack(alignment: .leading, spacing: Spacing.xs) {
                title
                content
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Tag Badge

private struct TagBadge: View {
    let tag: Tag
    
    var body: some View {
        Text("#\(tag.name)")
            .font(.caption)
            .padding(.horizontal, Spacing.s)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(hex: tag.colorHex).opacity(0.2))
            )
            .foregroundColor(Color(hex: tag.colorHex))
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        TransactionDetailView(transaction: Transaction(
            ledger: Ledger(name: "测试"),
            amount: 123.45,
            date: Date(),
            type: .expense
        ))
    }
    .modelContainer(for: [Transaction.self, Account.self, Category.self, Ledger.self, Tag.self])
}
