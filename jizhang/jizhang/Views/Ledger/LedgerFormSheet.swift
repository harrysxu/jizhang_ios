//
//  LedgerFormSheet.swift
//  jizhang
//
//  Created by Cursor on 2026/1/24.
//

import SwiftUI
import SwiftData

struct LedgerFormSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    @Environment(AppState.self) private var appState
    let ledger: Ledger?
    let viewModel: LedgerViewModel
    
    @Query private var ledgers: [Ledger]
    @State private var didLoad = false
    @State private var name: String = ""
    @State private var selectedIcon: String = "book.fill"
    @State private var selectedColor: String = "#007AFF"
    @State private var currencyCode: String = "CNY"
    
    @State private var showError = false
    @State private var errorMessage = ""
    
    private var isEditMode: Bool {
        ledger != nil
    }
    
    private var title: String {
        isEditMode ? "编辑账本" : "创建账本"
    }
    
    private let availableIcons = [
        (value: "book.fill", label: AppLocalization.string("打开的书")),
        (value: "book.closed.fill", label: AppLocalization.string("合上的书")),
        (value: "books.vertical.fill", label: AppLocalization.string("书架")),
        (value: "folder.fill", label: AppLocalization.string("文件夹")),
        (value: "briefcase.fill", label: AppLocalization.string("公文包")),
        (value: "bag.fill", label: AppLocalization.string("购物袋")),
        (value: "cart.fill", label: AppLocalization.string("购物车")),
        (value: "creditcard.fill", label: AppLocalization.string("银行卡")),
        (value: "dollarsign.circle.fill", label: AppLocalization.string("货币符号")),
        (value: "banknote.fill", label: AppLocalization.string("纸币")),
        (value: "wallet.pass.fill", label: AppLocalization.string("钱包")),
        (value: "star.fill", label: AppLocalization.string("星标"))
    ]
    
    private let availableColors = [
        (value: "#007AFF", label: AppLocalization.string("蓝色")),
        (value: "#FF3B30", label: AppLocalization.string("红色")),
        (value: "#FF9500", label: AppLocalization.string("橙色")),
        (value: "#FFCC00", label: AppLocalization.string("黄色")),
        (value: "#34C759", label: AppLocalization.string("绿色")),
        (value: "#00C7BE", label: AppLocalization.string("青色")),
        (value: "#32ADE6", label: AppLocalization.string("天蓝色")),
        (value: "#5856D6", label: AppLocalization.string("靛蓝色")),
        (value: "#AF52DE", label: AppLocalization.string("紫色")),
        (value: "#FF2D55", label: AppLocalization.string("粉红色")),
        (value: "#A2845E", label: AppLocalization.string("棕色")),
        (value: "#8E8E93", label: AppLocalization.string("灰色"))
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            // 自定义导航栏
            SheetNavigationBar(
                title: title,
                confirmText: "保存",
                confirmDisabled: name.isEmpty
            ) {
                saveLedger()
            }
            
            Form {
                // 账本名称
                Section("账本名称") {
                    TextField("请输入账本名称", text: $name)
                        .accessibilityIdentifier("ledger.name")
                }
                
                // 图标选择
                Section("选择图标") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 60))], spacing: Spacing.m) {
                        ForEach(availableIcons, id: \.value) { choice in
                            let icon = choice.value
                            Button {
                                selectedIcon = icon
                            } label: {
                                Image(systemName: icon)
                                    .font(.system(size: 24))
                                    .foregroundStyle(selectedIcon == icon ? Color(hex: selectedColor) : .gray)
                                    .frame(width: 50, height: 50)
                                    .background(
                                        Circle()
                                            .fill(selectedIcon == icon ? Color(hex: selectedColor).opacity(0.15) : Color.clear)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(choice.label))
                            .accessibilityIdentifier("ledger.icon.\(icon)")
                            .accessibilityAddTraits(selectedIcon == icon ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, Spacing.s)
                }
                
                // 颜色选择
                Section("选择颜色") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 50))], spacing: Spacing.m) {
                        ForEach(availableColors, id: \.value) { choice in
                            let color = choice.value
                            Button {
                                selectedColor = color
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: color))
                                        .frame(width: 42, height: 42)
                                    
                                    if selectedColor == color {
                                        Circle()
                                            .strokeBorder(.primary, lineWidth: 2)
                                            .frame(width: 48, height: 48)
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 20, weight: .bold))
                                            .foregroundStyle(color == "#5856D6" ? Color.white : Color.black)
                                    }
                                }
                            }
                            .frame(width: 48, height: 48)
                            .contentShape(Circle())
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(choice.label))
                            .accessibilityIdentifier("ledger.color.\(color)")
                            .accessibilityAddTraits(selectedColor == color ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, Spacing.s)
                }
                
                // 货币设置
                Section {
                    Picker("货币", selection: $currencyCode) {
                        Text("人民币 (CNY)").tag("CNY")
                        Text("美元 (USD)").tag("USD")
                        Text("欧元 (EUR)").tag("EUR")
                        Text("日元 (JPY)").tag("JPY")
                        Text("港币 (HKD)").tag("HKD")
                    }
                } header: {
                    Text("货币设置")
                } footer: {
                    if let ledger, ledger.currencyCode != currencyCode {
                        Text("更改币种后，原有金额将用新币种显示，数值不会按汇率换算。")
                            .foregroundStyle(Color.brandMuted)
                    }
                }
                
                // 预览
                Section("预览") {
                    HStack {
                        Image(systemName: selectedIcon)
                            .font(.system(size: 28, weight: .medium))
                            .foregroundStyle(Color(hex: selectedColor))
                            .frame(width: 50, height: 50)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            if name.isEmpty {
                                Text("未命名账本")
                                    .font(.headline)
                            } else {
                                Text(name)
                                    .font(.headline)
                            }
                            
                            Text(currencyCodeName(currencyCode))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        
                        Spacer()
                    }
                    .padding(.vertical, Spacing.s)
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
            loadLedger()
        }
    }
    
    private func loadLedger() {
        guard !didLoad else { return }
        didLoad = true
        if let ledger {
            name = ledger.name
            selectedIcon = ledger.iconName
            selectedColor = ledger.colorHex
            currencyCode = ledger.currencyCode
        } else {
            let used = Set(ledgers.map { $0.colorHex.uppercased() })
            let palette = availableColors.map(\.value)
            selectedColor = palette.first { !used.contains($0) } ?? selectedColor
        }
    }
    
    private func saveLedger() {
        do {
            if let ledger = ledger {
                try viewModel.updateLedger(
                    ledger,
                    name: name,
                    currencyCode: currencyCode,
                    colorHex: selectedColor,
                    iconName: selectedIcon
                )
            } else {
                try viewModel.createLedger(
                    name: name,
                    currencyCode: currencyCode,
                    colorHex: selectedColor,
                    iconName: selectedIcon,
                    subscriptionManager: appState.subscriptionManager
                )
                if appState.currentLedger == nil { appState.validateCurrentLedger() }
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
    
    private func currencyCodeName(_ code: String) -> String {
        switch code {
        case "CNY": return AppLocalization.string("人民币")
        case "USD": return AppLocalization.string("美元")
        case "EUR": return AppLocalization.string("欧元")
        case "JPY": return AppLocalization.string("日元")
        case "HKD": return AppLocalization.string("港币")
        default: return code
        }
    }
}

#Preview {
    LedgerFormSheet(
        ledger: nil,
        viewModel: LedgerViewModel(modelContext: ModelContext(try! ModelContainer(for: Ledger.self)))
    )
    .environment(AppState())
}
