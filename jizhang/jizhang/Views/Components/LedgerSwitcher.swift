//
//  LedgerSwitcher.swift
//  jizhang
//
//  Created by Cursor on 2026/1/25.
//

import SwiftUI
import SwiftData

/// 账本切换器 - 纯文字+箭头样式
/// 点击后触发左侧滑出的账本抽屉
struct LedgerSwitcher: View {
    @Environment(AppState.self) private var appState
    
    var body: some View {
        // 纯文字 + 箭头，无任何背景
        HStack(spacing: 4) {
            Text(appState.currentLedger?.name ?? AppLocalization.string("选择账本"))
                .font(.body.weight(.medium))
            
            Image(systemName: "chevron.right")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(.primary)
    }
}

/// 自定义导航栏 - 替代系统 Toolbar，避免胶囊背景样式
/// 用于主页面（首页、流水、报表、设置）
struct CustomNavigationBar<TrailingContent: View>: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String?
    let showLedgerSwitcher: Bool
    let trailingContent: TrailingContent
    
    init(
        title: String? = nil,
        showLedgerSwitcher: Bool = true,
        @ViewBuilder trailingContent: () -> TrailingContent = { EmptyView() }
    ) {
        self.title = title
        self.showLedgerSwitcher = showLedgerSwitcher
        self.trailingContent = trailingContent()
    }
    
    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize, let title {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    HStack {
                        ledgerButton
                        Spacer(minLength: Spacing.m)
                        trailingContent
                            .foregroundStyle(.primary)
                    }
                    Text(AppLocalization.string(title))
                        .font(.headline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                HStack {
                    ledgerButton
                    Spacer()
                    if let title {
                        Text(AppLocalization.string(title))
                            .font(.headline)
                        Spacer()
                    }
                    trailingContent
                        .foregroundStyle(.primary)
                }
            }
        }
        .frame(minHeight: 44) // 确保最小高度符合人机交互指南
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.m)
    }

    @ViewBuilder
    private var ledgerButton: some View {
        if showLedgerSwitcher {
            Button {
                HapticManager.light()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    appState.showLedgerDrawer = true
                }
            } label: {
                LedgerSwitcher()
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ledger.switcher")
        }
    }
}

/// Keep controls separate from the title when a long translation or Dynamic Type needs two rows.
private struct SheetHeader<Leading: View, Trailing: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        let heading = Text(AppLocalization.string(title))
            .font(.headline)
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
        ViewThatFits(in: .horizontal) {
            if !dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: Spacing.s) {
                    leading.frame(maxWidth: .infinity, alignment: .leading)
                    heading.fixedSize()
                    trailing.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            VStack(spacing: Spacing.xs) {
                HStack(spacing: Spacing.m) {
                    leading
                    Spacer(minLength: 0)
                    trailing
                }
                heading.fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(.plain)
        .font(.body)
        .frame(minHeight: 44)
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.s)
    }
}

/// 二级页面导航栏 - 带返回按钮和标题
/// 用于设置的子页面（账户管理、分类管理、预算管理等）
struct SubPageNavigationBar<TrailingContent: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let showBackButton: Bool
    let backButtonText: String
    let trailingContent: TrailingContent
    
    init(
        title: String,
        showBackButton: Bool = true,
        backButtonText: String = "返回",
        @ViewBuilder trailingContent: () -> TrailingContent = { EmptyView() }
    ) {
        self.title = title
        self.showBackButton = showBackButton
        self.backButtonText = backButtonText
        self.trailingContent = trailingContent()
    }
    
    var body: some View {
        SheetHeader(title: title) {
            if showBackButton {
                Button {
                    dismiss()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left").accessibilityHidden(true)
                        Text(AppLocalization.string(backButtonText))
                            .font(.body)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
            }
        } trailing: {
            trailingContent.foregroundStyle(.primary)
        }
    }
}

/// Sheet 页面导航栏 - 用于模态弹出页面
/// 带有取消和确认按钮
struct SheetNavigationBar: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let confirmText: String
    let confirmDisabled: Bool
    let onConfirm: () -> Void
    
    init(
        title: String,
        confirmText: String = "保存",
        confirmDisabled: Bool = false,
        onConfirm: @escaping () -> Void
    ) {
        self.title = title
        self.confirmText = confirmText
        self.confirmDisabled = confirmDisabled
        self.onConfirm = onConfirm
    }
    
    var body: some View {
        SheetHeader(title: title) {
            Button {
                dismiss()
            } label: {
                Text("取消")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
        } trailing: {
            Button(action: onConfirm) {
                Text(AppLocalization.string(confirmText))
                    .foregroundStyle(confirmDisabled ? Color.secondary : Color.brandEmerald)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .disabled(confirmDisabled)
        }
    }
}

/// 简单的 Sheet 导航栏 - 只有左侧关闭按钮
/// 用于只需要关闭功能的弹窗页面
struct SimpleCloseNavigationBar: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let closeText: String
    
    init(title: String, closeText: String = "关闭") {
        self.title = title
        self.closeText = closeText
    }
    
    var body: some View {
        SheetHeader(title: title) {
            Button {
                dismiss()
            } label: {
                Text(AppLocalization.string(closeText))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
        } trailing: {
            Color.clear.frame(width: 0, height: 0)
        }
    }
}

/// 简单的 Sheet 导航栏 - 只有左侧取消按钮
/// 用于 Picker 类型的弹窗
struct SimpleCancelNavigationBar: View {
    let title: String
    
    init(title: String) {
        self.title = title
    }
    
    var body: some View {
        SimpleCloseNavigationBar(title: title, closeText: "取消")
    }
}

/// 灵活的 Sheet 导航栏 - 可自定义左右按钮
/// 用于需要自定义按钮文字的弹窗
struct FlexibleSheetNavigationBar: View {
    let title: String
    let leftText: String
    let rightText: String
    let leftAction: () -> Void
    let rightAction: () -> Void
    
    init(
        title: String,
        leftText: String,
        rightText: String,
        leftAction: @escaping () -> Void,
        rightAction: @escaping () -> Void
    ) {
        self.title = title
        self.leftText = leftText
        self.rightText = rightText
        self.leftAction = leftAction
        self.rightAction = rightAction
    }
    
    var body: some View {
        SheetHeader(title: title) {
            Button(action: leftAction) {
                Text(AppLocalization.string(leftText))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
        } trailing: {
            Button(action: rightAction) {
                Text(AppLocalization.string(rightText))
                    .fontWeight(.semibold)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
    }
}

#Preview("Ledger Switcher") {
    VStack(spacing: 20) {
        CustomNavigationBar(title: nil) {
            Button {
            } label: {
                Image(systemName: "square.and.arrow.up")
            }
        }
        .background(Color.gray.opacity(0.1))
        
        Spacer()
    }
    .modelContainer(for: [Ledger.self])
    .environment(AppState())
}
