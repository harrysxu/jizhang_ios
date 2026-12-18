//
//  SubscriptionView.swift
//  jizhang
//
//  Created by Cursor on 2026/1/27.
//
//  订阅页面

import SwiftUI
import StoreKit

/// 订阅页面
struct SubscriptionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    
    var onComparisonUnlocked: (() -> Void)?

    @State private var selectedID: String?
    @State private var showMessage = false
    @State private var message = ""
    @State private var isVisible = false

    private var subscriptionManager: SubscriptionManager { appState.subscriptionManager }
    private var isComparison: Bool { onComparisonUnlocked != nil }
    private var selectedProduct: Product? {
        subscriptionManager.availableProducts.first { $0.id == selectedID }
    }

    var body: some View {
        VStack(spacing: 0) {
            SimpleCloseNavigationBar(title: isComparison ? "月度对比" : "升级高级版")
            ScrollView {
                VStack(spacing: isComparison ? Spacing.m : Spacing.xxl) {
                    if isComparison {
                        MonthlyComparisonExample(currencyCode: appState.currentLedger?.currencyCode ?? AppConstants.defaultCurrencyCode)
                    } else {
                        headerSection
                        featureComparisonSection
                    }

                    subscriptionOptionsSection
                    restorePurchaseSection
                    if isComparison {
                        DisclosureGroup("查看全部权益") {
                            featureComparisonSection.padding(.top, Spacing.m)
                        }
                        .foregroundStyle(.primary)
                        .padding(Spacing.m)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    }
                    termsSection
                }
                .frame(maxWidth: 540)
                .padding(.horizontal, Spacing.l)
                .padding(.vertical, isComparison ? Spacing.s : Spacing.xl)
            }
        }
        .background(Color(.systemGroupedBackground))
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .task { await subscriptionManager.loadProducts() }
        .onChange(of: subscriptionManager.hasPremiumAccess) { _, active in
            // 已批准的待处理交易也能继续，但不打断已离开此页的用户。
            if active && isComparison && !subscriptionManager.isPurchasing { finishComparison() }
        }
        .alert("购买与恢复", isPresented: $showMessage) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(spacing: Spacing.m) {
            // 图标
            Image(systemName: "crown.fill")
                .font(.system(size: 60))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.yellow, .orange],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            
            // 当前状态
            if subscriptionManager.subscriptionStatus.isPremium {
                VStack(spacing: Spacing.xs) {
                    Text("您已是\(subscriptionManager.subscriptionStatus.displayName)用户")
                        .font(.title3)
                        .fontWeight(.semibold)
                    
                    if case .premium(let expiresAt) = subscriptionManager.subscriptionStatus,
                       let expiry = expiresAt {
                        Text("有效期至: \(expiry.formatted(.dateTime.year().month().day()))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                VStack(spacing: Spacing.xs) {
                    Text("解锁全部功能")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("升级高级版，享受完整记账体验")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, Spacing.l)
    }
    
    // MARK: - Feature Comparison Section
    
    private var featureComparisonSection: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text("功能对比")
                .font(.headline)
                .padding(.horizontal, Spacing.xs)
            
            VStack(spacing: 0) {
                // 表头
                HStack {
                    Text("功能")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    Text("免费版")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .frame(width: 60)
                    
                    Text("高级版")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(.orange)
                        .frame(width: 60)
                }
                .padding(.horizontal, Spacing.m)
                .padding(.vertical, Spacing.s)
                .background(Color(.secondarySystemGroupedBackground))
                
                Divider()
                
                // 基础功能 - 免费版支持
                FeatureRow(name: "首页和流水", freeAccess: true, premiumAccess: true)
                FeatureRow(name: "记一笔", freeAccess: true, premiumAccess: true)
                FeatureRow(name: "基础报表(总览)", freeAccess: true, premiumAccess: true)
                FeatureRow(name: "查看默认账户", freeAccess: true, premiumAccess: true)
                FeatureRow(name: "查看默认分类", freeAccess: true, premiumAccess: true)
                FeatureRow(name: "iCloud同步", freeAccess: true, premiumAccess: true)
                FeatureRow(name: "基础预算（每个账本）", freeValue: "1 个", premiumValue: "不限")
                FeatureRow(name: "账本（含归档）", freeValue: "\(LedgerAccess.freeLimit) 个", premiumValue: "不限")
                
                // 高级功能 - 仅Pro支持
                FeatureRow(name: "完整报表分析", freeAccess: false, premiumAccess: true)
                FeatureRow(name: "自定义账户", freeAccess: false, premiumAccess: true)
                FeatureRow(name: "自定义分类", freeAccess: false, premiumAccess: true)
                FeatureRow(name: "预算结转", freeAccess: false, premiumAccess: true)
                FeatureRow(name: "流水和报表导出 CSV", freeAccess: false, premiumAccess: true)
                FeatureRow(name: "账本备份导入", freeAccess: false, premiumAccess: true)
                FeatureRow(name: "账本备份导出", premiumAccess: true, freeValue: "超额时", isLast: true)
            }
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: CornerRadius.medium))
            Text("免费版可用 \(LedgerAccess.freeLimit) 个账本。已有账本均可继续使用，超过 \(LedgerAccess.freeLimit) 个时还可逐本导出备份。")
                .font(.footnote)
                .foregroundStyle(Color.brandMuted)
        }
    }
    
    private var subscriptionOptionsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("选择方案").font(.headline)
            if subscriptionManager.isLoadingProducts {
                ProgressView("正在获取当地价格…")
                    .frame(maxWidth: .infinity, minHeight: 88)
            } else if subscriptionManager.availableProducts.isEmpty {
                Text("暂时无法获取可购方案，请检查网络后重试。")
                    .font(.subheadline)
                    .foregroundStyle(Color.brandMuted)
                Button("重新加载") {
                    Task { await subscriptionManager.loadProducts() }
                }
                .frame(minHeight: 44)
            } else {
                if let product = subscriptionManager.monthlyProduct {
                    option(product, title: AppLocalization.string("月订阅"), detail: AppLocalization.string("每月自动续期"))
                }
                if let product = subscriptionManager.yearlyProduct {
                    option(product, title: AppLocalization.string("年订阅"), detail: AppLocalization.string("每年自动续期"))
                }
                if let product = subscriptionManager.lifetimeProduct {
                    option(product, title: AppLocalization.string("买断"), detail: AppLocalization.string("一次付费，不自动续期"))
                }

                Button {
                    guard let selectedProduct else { return }
                    Task { handle(await subscriptionManager.purchase(selectedProduct)) }
                } label: {
                    Group {
                        if subscriptionManager.isPurchasing {
                            ProgressView().tint(.white)
                        } else if let selectedProduct {
                            let verb = AppLocalization.string(selectedProduct.id == SubscriptionProducts.lifetimeID ? "购买终身版" : "立即订阅")
                            let price = selectedProduct.displayPrice
                            let action = Text("\(verb) · \(price)")
                            ViewThatFits(in: .horizontal) {
                                action.fixedSize(horizontal: true, vertical: false)
                                VStack(spacing: Spacing.xxs) {
                                    Text(verb)
                                    Text(price).fixedSize(horizontal: false, vertical: true)
                                }
                                .multilineTextAlignment(.center)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(action)
                        } else {
                            Text("请选择方案")
                        }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .padding(.horizontal, Spacing.m)
                    .padding(.vertical, Spacing.xs)
                    .background(selectedProduct == nil ? Color(.tertiarySystemFill) : Color.primaryBlue,
                                in: RoundedRectangle(cornerRadius: 18))
                    .foregroundStyle(selectedProduct == nil ? Color.brandInk : Color.white)
                }
                .buttonStyle(.plain)
                .disabled(selectedProduct == nil || subscriptionManager.isPurchasing)
                .accessibilityIdentifier("subscription.purchase")
                .padding(.top, Spacing.xs)
            }
        }
    }

    private func option(_ product: Product, title: String, detail: String) -> some View {
        let selected = product.id == selectedID
        return Button {
            selectedID = product.id
        } label: {
            HStack(spacing: Spacing.m) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? Color.brandEmerald : Color.brandMuted)
                ViewThatFits(in: .horizontal) {
                    HStack {
                        planTitle(title, detail: detail)
                        Spacer()
                        Text(product.displayPrice).font(.headline).fixedSize()
                    }
                    VStack(alignment: .leading) {
                        planTitle(title, detail: detail)
                        Text(product.displayPrice).font(.headline).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(Spacing.m)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selected ? Color.brandEmerald : .clear, lineWidth: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title)，\(product.displayPrice)，\(detail)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("subscription.\(product.id)")
        .disabled(subscriptionManager.isPurchasing)
    }

    private func planTitle(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(title).font(.headline)
            Text(detail).font(.caption).foregroundStyle(Color.brandMuted)
        }
    }

    private var restorePurchaseSection: some View {
        Button("恢复购买") {
            Task { handle(await subscriptionManager.restorePurchases(), restoring: true) }
        }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.plain)
        .foregroundStyle(Color.brandEmerald)
        .padding(.horizontal, Spacing.s)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .disabled(subscriptionManager.isPurchasing)
    }

    // MARK: - Terms Section
    
    private var termsSection: some View {
        VStack(spacing: Spacing.s) {
            Text("订阅说明")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
            
            Text("""
            • 买断只需一次付费，不自动续期
            • 订阅将自动续期，除非在当前订阅期结束前至少24小时关闭自动续期
            • 账户将在当前订阅期结束前24小时内收取续期费用
            • 您可以在App Store账户设置中管理订阅和关闭自动续期
            • 购买确认后，款项将从您的Apple ID账户中扣除
            """)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            
            // 隐私政策和服务条款链接
            HStack(spacing: Spacing.l) {
                Link(destination: AppLegalLinks.privacy) {
                    Text("隐私政策")
                        .font(.caption)
                        .foregroundStyle(.blue)
                        .underline()
                }
                
                Text("•")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                Link(destination: AppLegalLinks.terms) {
                    Text("服务条款")
                        .font(.caption)
                        .foregroundStyle(.blue)
                        .underline()
                }
            }
            .padding(.top, Spacing.s)
        }
        .padding(.top, Spacing.m)
    }
    
    private func finishComparison() {
        guard isVisible, subscriptionManager.hasAccess(to: .comparisonReport) else { return }
        isVisible = false
        onComparisonUnlocked?()
        dismiss()
    }

    private func handle(_ outcome: PurchaseOutcome, restoring: Bool = false) {
        guard isVisible else { return }
        switch outcome {
        case .success where isComparison:
            finishComparison()
            return
        case .success where !restoring:
            dismiss()
            return
        case .success:
            message = AppLocalization.format("已恢复%@权益。", subscriptionManager.subscriptionStatus.displayName)
        case .cancelled:
            if isComparison { dismiss() }
            return
        case .pending:
            message = AppLocalization.string("购买正在等待批准。批准前可以继续使用基础报表。")
        case .failed(let reason):
            message = reason
        }
        showMessage = true
    }
}

private struct MonthlyComparisonExample: View {
    let currencyCode: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Label("示例数据 · 高级版", systemImage: "chart.bar.xaxis")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.brandEmerald)
                .accessibilityIdentifier("comparison.example")
            Text("本月比上月少花 \(Decimal(240).formatAmount(currencyCode: currencyCode))")
                .accessibilityIdentifier("comparison.example.saving")
                .font(.title3.bold())
                .fixedSize(horizontal: false, vertical: true)
            bar(AppLocalization.string("上月"), amount: 1200, color: .secondary)
            bar(AppLocalization.string("本月"), amount: 960, color: .brandEmerald)
            Text("解锁后可对比自己的收支，查看各分类的变化。")
                .font(.footnote)
                .foregroundStyle(Color.brandMuted)
        }
        .padding(Spacing.l)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func bar(_ month: String, amount: Int, color: Color) -> some View {
        let figure = Text(Decimal(amount).toCurrencyString(currencyCode: currencyCode))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.65)
        let progress = ProgressView(value: Double(amount), total: 1200)
            .tint(color)
            .accessibilityHidden(true)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.m) {
                Text(month).fixedSize()
                progress.frame(minWidth: 72)
                figure.fixedSize()
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(month)
                figure
                progress
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(month)支出 \(Decimal(amount).formatAmount(currencyCode: currencyCode))")
    }
}

// MARK: - Feature Row

private struct FeatureRow: View {
    let name: LocalizedStringKey
    var freeAccess: Bool? = nil
    var premiumAccess: Bool? = nil
    var freeValue: LocalizedStringKey? = nil
    var premiumValue: LocalizedStringKey? = nil
    var isLast: Bool = false
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(name)
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                // 免费版列
                if let value = freeValue {
                    Text(value)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(.secondary)
                        .frame(width: 60)
                } else if let access = freeAccess {
                    Image(systemName: access ? "checkmark" : "xmark")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(access ? .green : .secondary)
                        .frame(width: 60)
                }
                
                // 高级版列
                if let value = premiumValue {
                    Text(value)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(.orange)
                        .frame(width: 60)
                } else if let access = premiumAccess {
                    Image(systemName: access ? "checkmark" : "xmark")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(access ? .orange : .secondary)
                        .frame(width: 60)
                }
            }
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.s)
            
            if !isLast {
                Divider()
                    .padding(.leading, Spacing.m)
            }
        }
    }
}

// MARK: - Preview

#Preview {
    SubscriptionView()
        .environment(AppState())
}
