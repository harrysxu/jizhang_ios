//
//  SettingsView.swift
//  jizhang
//
//  Created by Cursor on 2026/1/24.
//
//  设置页面
//

import SwiftUI
import SwiftData

/// 设置页面
struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    
    @Query private var ledgers: [Ledger]

    @State private var showSubscriptionSheet = false
    @State private var showCloudSyncDetail = false
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 自定义导航栏 - 无胶囊背景，无标题
                CustomNavigationBar(title: nil) {
                    EmptyView()
                }
                
                List {
                    // 订阅状态
                    Section {
                        subscriptionStatusRow
                    }
                    
                    // 当前账本设置
                    Section {
                        // 账户管理 - 只读模式
                        NavigationLink {
                            AccountManagementView()
                        } label: {
                            HStack {
                                SettingsRow(
                                    iconName: "creditCard",
                                    iconColor: .green,
                                    title: "账户管理"
                                )
                                if !appState.subscriptionManager.hasAccess(to: .accountManagement) {
                                    Image(systemName: "eye")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        
                        // 分类管理 - 只读模式
                        NavigationLink {
                            CategoryManagementView()
                        } label: {
                            HStack {
                                SettingsRow(
                                    iconName: "folder",
                                    iconColor: .orange,
                                    title: "分类管理"
                                )
                                if !appState.subscriptionManager.hasAccess(to: .categoryManagement) {
                                    Image(systemName: "eye")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        
                        // 预算管理 - 只读模式
                        NavigationLink {
                            BudgetView()
                        } label: {
                            HStack {
                                SettingsRow(
                                    iconName: "piggyBank",
                                    iconColor: .purple,
                                    title: "预算管理"
                                )
                                if !appState.subscriptionManager.hasAccess(to: .budgetManagement) {
                                    Image(systemName: "eye")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    } header: {
                        Text("当前账本设置").font(.headline).foregroundStyle(Color(uiColor: .label))
                    }
                    
                    // 同步、备份与数据操作
                    Section {
                        Button {
                            showCloudSyncDetail = true
                        } label: {
                            HStack {
                                SettingsRow(
                                    iconName: "cloud",
                                    iconColor: .blue,
                                    title: "iCloud同步"
                                )
                                Spacer()
                                
                                CloudSyncStatusView(cloudKitService: appState.cloudKitService, showText: false)
                                
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .buttonStyle(.plain)

                        // 测试数据填充（仅在DEBUG模式显示）
                        #if DEBUG
                        NavigationLink {
                            TestDataGeneratorView()
                        } label: {
                            SettingsRow(
                                iconName: "flask",
                                iconColor: .purple,
                                title: "填充测试数据"
                            )
                        }
                        #endif
                        
                        if appState.subscriptionManager.ledgerAccess(count: ledgers.count).canExportBackup {
                            NavigationLink {
                                LedgerExportView()
                            } label: {
                                exportRow
                            }
                        } else {
                            PremiumNavigationLink(feature: .exportLedger) {
                                LedgerExportView()
                            } label: {
                                exportRow
                            }
                        }

                        // 导入账本 - 高级功能
                        PremiumNavigationLink(feature: .importLedger) {
                            LedgerImportView()
                        } label: {
                            SettingsRow(
                                iconName: "download",
                                iconColor: .green,
                                title: "导入账本"
                            )
                        }
                        
                        // 重置账本 - 高级功能
                        PremiumNavigationLink(feature: .resetLedger) {
                            ResetLedgersView()
                        } label: {
                            SettingsRow(
                                iconName: "arrowCounterClockwise",
                                iconColor: .orange,
                                title: "重置账本"
                            )
                        }
                        
                        // 删除账本 - 高级功能
                        PremiumNavigationLink(feature: .deleteLedger) {
                            DeleteLedgersView()
                        } label: {
                            SettingsRow(
                                iconName: "trash",
                                iconColor: .red,
                                title: "删除账本"
                            )
                        }
                    } header: {
                        Text("数据管理").font(.headline).foregroundStyle(Color(uiColor: .label))
                    }

                    // 关于与法律
                    Section {
                        NavigationLink {
                            AboutLegalView()
                        } label: {
                            SettingsRow(
                                iconName: "info",
                                iconColor: .brandEmerald,
                                title: "关于与法律"
                            )
                        }
                        .accessibilityIdentifier("settings.aboutLegal")
                    } header: {
                        Text("关于").font(.headline).foregroundStyle(Color(uiColor: .label))
                    }
                }
                .font(.body)
                .contentMargins(.bottom, Layout.tabBarBottomPadding, for: .scrollContent)
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarHidden(true)
            .sheet(isPresented: $showSubscriptionSheet) {
                SubscriptionView()
            }
            .sheet(isPresented: $showCloudSyncDetail) {
                NavigationStack {
                    CloudSyncStatusDetailView(cloudKitService: appState.cloudKitService)
                }
            }
        }
    }
    
    // MARK: - Subscription Status Row
    
    private var exportRow: some View {
        SettingsRow(iconName: "upload", iconColor: .blue, title: "导出账本")
    }

    private var subscriptionStatusRow: some View {
        Button {
            showSubscriptionSheet = true
        } label: {
            HStack(spacing: Spacing.m) {
                // 图标
                Image(systemName: "crown.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(
                        appState.subscriptionManager.subscriptionStatus.isPremium
                        ? LinearGradient(colors: [.yellow, .orange], startPoint: .topLeading, endPoint: .bottomTrailing)
                        : LinearGradient(colors: [.gray, .gray], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .frame(width: 30)
                    .accessibilityHidden(true)

                // 状态文字
                VStack(alignment: .leading, spacing: 2) {
                    Text(appState.subscriptionManager.subscriptionStatus.displayName)
                        .font(.body)
                        .foregroundStyle(.primary)
                    
                    if appState.subscriptionManager.subscriptionStatus.isPremium {
                        if case .premium(let expiresAt) = appState.subscriptionManager.subscriptionStatus,
                           let expiry = expiresAt {
                            Text("有效期至 \(expiry.formatted(.dateTime.year().month().day()))")
                                .font(.caption)
                                .foregroundStyle(Color.brandMuted)
                        } else if case .lifetime = appState.subscriptionManager.subscriptionStatus {
                            Text("终身有效")
                                .font(.caption)
                                .foregroundStyle(Color.brandMuted)
                        }
                    } else {
                        Text("点击升级解锁全部功能")
                            .font(.caption)
                            .foregroundStyle(Color.brandMuted)
                    }
                }
                
                Spacer()
                
                // Avoid repeating the upgrade action beside the explanation at larger sizes.
                if !appState.subscriptionManager.subscriptionStatus.isPremium && !dynamicTypeSize.isAccessibilitySize {
                    Text("升级")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(Color.brandEmerald)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Settings Row

private struct SettingsRow: View {
    let iconName: String
    let iconColor: Color
    let title: String
    
    var body: some View {
        HStack {
            PhosphorIcon.icon(named: iconName, weight: .fill)
                .frame(width: 22, height: 22)
                .foregroundStyle(iconColor)
                .frame(width: 30)
                .accessibilityHidden(true)
            
            Text(AppLocalization.string(title))
                .font(.body)
                .foregroundStyle(Color.brandInk)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AppLocalization.string(title))
    }
}

// MARK: - Preview

#Preview {
    SettingsView()
        .environment(AppState())
}
