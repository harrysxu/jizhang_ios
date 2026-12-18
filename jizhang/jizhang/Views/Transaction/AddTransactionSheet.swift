//
//  AddTransactionSheet.swift
//  jizhang
//
//  Created by Cursor on 2026/1/24.
//

import SwiftUI
import SwiftData

/// 快速记账Sheet
struct AddTransactionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState
    
    var onSaved: (() -> Void)? = nil
    @ScaledMetric(relativeTo: .subheadline) private var quickAmountWidth = 108.0
    @State private var viewModel = AddTransactionViewModel()
    @FocusState private var isAmountFocused: Bool
    @State private var invalidAmount = false
    @State private var isSaving = false
    
    var body: some View {
        VStack(spacing: 0) {
            // 自定义导航栏
            SimpleCancelNavigationBar(title: "记一笔")

            ScrollView {
                VStack(spacing: 0) {
                    // 类型切换
                    TransactionTypeSegment(selectedType: $viewModel.type)
                        .padding(.top, Spacing.m)

                    // 金额输入 - 使用系统键盘
                    AmountInputField(
                        amount: $viewModel.amount,
                        isFocused: $isAmountFocused,
                        invalidInput: $invalidAmount,
                        currencyCode: appState.currentLedger?.currencyCode ?? "CNY"
                    )
                    .padding(.vertical, Spacing.l)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: quickAmountWidth), spacing: Spacing.s)], spacing: Spacing.xs) {
                        ForEach([20, 50, 100], id: \.self) { value in
                            Button {
                                invalidAmount = false
                                viewModel.amount = Decimal(value)
                            } label: {
                                Text(Decimal(value).toCurrencyString(currencyCode: appState.currentLedger?.currencyCode ?? AppConstants.defaultCurrencyCode))
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .frame(maxWidth: .infinity, minHeight: 32)
                            }
                            .buttonStyle(.bordered)
                            .frame(minHeight: 44)
                        }
                        if appState.currentLedger?.transactions?.contains(where: { $0.type != .adjustment }) == true {
                            Button {
                                invalidAmount = false
                                viewModel.repeatLastTransaction()
                            } label: {
                                Label("上一笔", systemImage: "arrow.counterclockwise")
                                    .frame(minHeight: 44)
                            }
                        }
                    }
                    .font(.subheadline)
                    .padding(.horizontal, Spacing.m)

                    // 快速选择分类区域
                    if viewModel.type != .transfer && !viewModel.quickSelectCategories.isEmpty {
                        QuickCategorySelection(
                            categories: viewModel.quickSelectCategories,
                            selectedCategory: viewModel.selectedCategory,
                            onSelect: { category in
                                viewModel.selectQuickCategory(category)
                            }
                        )
                        .padding(.horizontal, Spacing.m)
                    }

                    Divider()
                        .padding(.vertical, Spacing.s)

                    SelectionArea(viewModel: viewModel)
                        .padding(.horizontal, Spacing.m)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            
            // 底部确认按钮
            Button(action: {
                Task {
                    isSaving = true
                    defer { isSaving = false }
                    do {
                        let receipt = try await viewModel.saveTransaction()
                        appState.offerUndoForCreatedTransaction(receipt)
                        onSaved?()
                        dismiss()
                    } catch {
                        // 错误已在viewModel中处理
                    }
                }
            }) {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                    Group {
                        if isSaving {
                            Text("正在保存")
                        } else {
                            Text("保存")
                        }
                    }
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
            .disabled(invalidAmount || !viewModel.isValid || isSaving)
            .buttonStyle(ScaleButtonStyle())
            .padding(.horizontal, Spacing.m)
            .padding(.bottom, Spacing.m)
        }
        .background(Color(.systemBackground))
        .onAppear {
            viewModel.configure(modelContext: modelContext, appState: appState)
            // 自动聚焦金额输入
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                isAmountFocused = true
            }
        }
        .alert("错误", isPresented: $viewModel.showErrorAlert) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Selection Area

private struct SelectionArea: View {
    @Bindable var viewModel: AddTransactionViewModel
    @State private var showMoreFields = false

    var body: some View {
        VStack(spacing: Spacing.m) {
            // 第一行：根据类型显示不同内容
            if viewModel.type == .transfer {
                // 转账模式：转出账户和转入账户
                TransactionFieldRow {
                    // 转出账户
                    TransactionSelectionCard(
                        icon: "arrow.up.circle.fill",
                        iconColor: .red,
                        title: "转出账户",
                        value: viewModel.selectedAccount?.name ?? AppLocalization.string("请选择"),
                        showArrow: true
                    ) {
                        viewModel.showAccountPicker = true
                    }
                    .frame(maxWidth: .infinity)
                    
                    // 转入账户
                    TransactionSelectionCard(
                        icon: "arrow.down.circle.fill",
                        iconColor: .green,
                        title: "转入账户",
                        value: viewModel.selectedToAccount?.name ?? AppLocalization.string("请选择"),
                        showArrow: true
                    ) {
                        viewModel.showToAccountPicker = true
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                // 收支模式：账户和分类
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
            }
            
            DisclosureGroup("更多字段", isExpanded: $showMoreFields) {
                VStack(spacing: Spacing.m) {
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

                        // 时间
                        TransactionSelectionCard(
                            icon: "clock",
                            iconColor: .green,
                            title: "时间",
                            value: viewModel.date.timeString,
                            showArrow: true
                        ) {
                            viewModel.showTimePicker = true
                        }
                        .frame(maxWidth: .infinity)
                    }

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
                .padding(.top, Spacing.s)
            }
            .font(.subheadline)
        }
        .sheet(isPresented: $viewModel.showAccountPicker) {
            AccountPickerSheet(selectedAccount: $viewModel.selectedAccount)
        }
        .sheet(isPresented: $viewModel.showToAccountPicker) {
            AccountPickerSheet(
                selectedAccount: $viewModel.selectedToAccount,
                excludeAccount: viewModel.selectedAccount
            )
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
        .sheet(isPresented: $viewModel.showTimePicker) {
            TimePickerSheet(selectedDate: $viewModel.date)
        }
        .sheet(isPresented: $viewModel.showNotePicker) {
            NoteInputSheet(note: $viewModel.note)
        }
    }
}

// MARK: - Selection Card

struct TransactionFieldRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ViewBuilder let content: () -> Content

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.m))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.m))
        layout { content() }
    }
}

struct TransactionSelectionCard: View {
    let icon: String
    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 16
    var categoryIcon: String? = nil
    let iconColor: Color
    let title: String
    let value: String
    let showArrow: Bool
    var valueLineLimit: Int? = nil
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                // 顶部：图标和标题
                HStack(spacing: 6) {
                    Group {
                        if let categoryIcon {
                            PhosphorIcon.icon(named: categoryIcon)
                        } else {
                            Image(systemName: icon).resizable().scaledToFit()
                        }
                    }
                    .frame(width: iconSize, height: iconSize)
                    .foregroundStyle(iconColor)
                    .accessibilityHidden(true)
                    
                    Text(AppLocalization.string(title))
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    if showArrow {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10))
                            .foregroundColor(.gray.opacity(0.5))
                    }
                }
                
                // 底部：值
                Text(value)
                    .font(.subheadline)
                    .foregroundColor(value == AppLocalization.string("请选择") || value == AppLocalization.string("添加备注") ? .secondary : .primary)
                    .lineLimit(valueLineLimit)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(.systemGray6))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(AppLocalization.format("%@，%@", AppLocalization.string(title), value)))
        .accessibilityIdentifier("transaction.selection.\(title)")
    }
}

// MARK: - Date Picker Sheet

private struct DatePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedDate: Date
    
    var body: some View {
        VStack(spacing: 0) {
            // 自定义导航栏
            SimpleCloseNavigationBar(title: "选择日期", closeText: "完成")
            
            DatePicker(
                "选择日期",
                selection: $selectedDate,
                displayedComponents: [.date]
            )
            .datePickerStyle(.graphical)

            .padding()
        }
        .background(Color(.systemBackground))
        .presentationDetents([.medium])
    }
}

// MARK: - Time Picker Sheet

private struct TimePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedDate: Date
    
    @State private var selectedTime: Date
    
    init(selectedDate: Binding<Date>) {
        self._selectedDate = selectedDate
        self._selectedTime = State(initialValue: selectedDate.wrappedValue)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // 自定义导航栏
            SheetNavigationBar(
                title: "选择时间",
                confirmText: "完成"
            ) {
                // 合并日期和时间
                selectedDate = Date.combine(date: selectedDate, time: selectedTime)
                dismiss()
            }
            
            VStack(spacing: Spacing.l) {
                DatePicker(
                    "选择时间",
                    selection: $selectedTime,
                    displayedComponents: .hourAndMinute
                )
                .datePickerStyle(.wheel)
                .labelsHidden()

                
                Spacer()
            }
            .padding(.top, Spacing.l)
        }
        .background(Color(.systemBackground))
        .presentationDetents([.medium])
    }
}

// MARK: - Note Input Sheet

struct NoteInputSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var note: String
    @State private var draft: String

    init(note: Binding<String>) {
        _note = note
        _draft = State(initialValue: note.wrappedValue)
    }
    
    @FocusState private var isFocused: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            // 自定义导航栏
            SheetNavigationBar(
                title: "添加备注",
                confirmText: "完成"
            ) {
                note = draft
                dismiss()
            }

            VStack(spacing: Spacing.m) {
                TextEditor(text: $draft)
                    .accessibilityLabel("备注")
                    .frame(minHeight: 150)
                    .padding(Spacing.s)
                    .background(
                        RoundedRectangle(cornerRadius: CornerRadius.small)
                            .fill(Color(.systemGray6))
                    )
                    .focused($isFocused)
                    .padding()
                
                Spacer()
            }
        }
        .background(Color(.systemBackground))
        .onAppear {
            isFocused = true
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Quick Category Selection

/// 快速分类按可用宽度和系统字号换行。
private struct QuickCategorySelection: View {
    let categories: [Category]
    let selectedCategory: Category?
    let onSelect: (Category) -> Void
    
    @ScaledMetric(relativeTo: .caption) private var cellWidth: CGFloat = 108

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: cellWidth), spacing: Spacing.s)], spacing: Spacing.s) {
            ForEach(categories.prefix(10)) { category in
                QuickCategoryButton(
                    category: category,
                    isSelected: selectedCategory?.id == category.id,
                    onTap: { onSelect(category) }
                )
            }
        }
        .padding(.vertical, Spacing.s)
    }
}

/// 快速分类按钮
private struct QuickCategoryButton: View {
    let category: Category
    let isSelected: Bool
    let onTap: () -> Void
    
    private var displayName: String {
        // 如果是子分类，显示简短名称
        category.name
    }
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 4) {
                PhosphorIcon.icon(named: category.iconName, weight: isSelected ? .fill : .regular)
                    .frame(width: 14, height: 14)
                
                Text(displayName)
                    .font(.caption.weight(.medium))
                    .lineLimit(2)
                    .foregroundStyle(.primary)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption.bold())
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .foregroundStyle(Color(hex: category.colorHex))
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(hex: category.colorHex).opacity(isSelected ? 0.20 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color(hex: category.colorHex).opacity(isSelected ? 1 : 0.25), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Preview

#Preview {
    AddTransactionSheet()
        .modelContainer(for: [Transaction.self, Account.self, Category.self, Ledger.self, Tag.self])
        .environment(AppState())
}
