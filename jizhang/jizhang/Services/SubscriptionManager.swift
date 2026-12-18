//
//  SubscriptionManager.swift
//  jizhang
//
//  Created by Cursor on 2026/1/27.
//
//  订阅管理服务 - 使用 StoreKit 2

import Foundation
import StoreKit

/// 订阅状态枚举
enum SubscriptionStatus: Equatable {
    case free                           // 免费用户
    case premium(expiresAt: Date?)      // 订阅用户（月/年）
    case lifetime                       // 买断用户
    
    var isPremium: Bool {
        switch self {
        case .free:
            return false
        case .premium(let expiresAt):
            return expiresAt.map { $0 > Date() } ?? false
        case .lifetime:
            return true
        }
    }
    
    var displayName: String {
        switch self {
        case .free:
            return AppLocalization.string("免费版")
        case .premium:
            return AppLocalization.string(isPremium ? "高级版" : "免费版")
        case .lifetime:
            return AppLocalization.string("终身版")
        }
    }
}

/// 付费功能枚举
enum PremiumFeature: String, CaseIterable {
    case accountManagement = "账户管理"
    case categoryManagement = "分类管理"
    case budgetManagement = "预算管理"
    case exportData = "数据导出"
    case exportLedger = "导出账本"
    case importLedger = "导入账本"
    case deleteLedger = "删除账本"
    case resetLedger = "重置账本"
    case comparisonReport = "对比分析"
    case trendReport = "趋势分析"
    case accountStatistics = "账户统计"
    
    var description: String {
        switch self {
        case .accountManagement:
            return AppLocalization.string("自定义账户，管理多个银行卡、现金等")
        case .categoryManagement:
            return AppLocalization.string("自定义收支分类，个性化记账")
        case .budgetManagement:
            return AppLocalization.string("每本可免费创建 1 个基础预算，高级版支持更多预算和结转")
        case .exportData:
            return AppLocalization.string("导出 CSV，可用 Excel 打开")
        case .exportLedger:
            return AppLocalization.string("将账本数据导出为备份文件")
        case .importLedger:
            return AppLocalization.string("从备份文件导入账本数据")
        case .deleteLedger:
            return AppLocalization.string("删除不需要的账本")
        case .resetLedger:
            return AppLocalization.string("重置账本数据")
        case .comparisonReport:
            return AppLocalization.string("月度/年度对比分析")
        case .trendReport:
            return AppLocalization.string("净资产趋势分析")
        case .accountStatistics:
            return AppLocalization.string("账户收支统计")
        }
    }

    var displayName: String {
        AppLocalization.string(rawValue)
    }
    
    var iconName: String {
        switch self {
        case .accountManagement:
            return "creditcard"
        case .categoryManagement:
            return "folder"
        case .budgetManagement:
            return "chart.pie"
        case .exportData:
            return "square.and.arrow.up"
        case .exportLedger:
            return "square.and.arrow.up.on.square"
        case .importLedger:
            return "square.and.arrow.down.on.square"
        case .deleteLedger:
            return "trash"
        case .resetLedger:
            return "arrow.counterclockwise"
        case .comparisonReport:
            return "chart.bar.doc.horizontal"
        case .trendReport:
            return "chart.line.uptrend.xyaxis"
        case .accountStatistics:
            return "building.columns"
        }
    }
}

enum PurchaseOutcome: Equatable {
    case success
    case cancelled
    case pending
    case failed(String)
}

/// 所有授权决定来自 StoreKit 当前已验证权益，不从 App Group 字符串推断。
@MainActor
@Observable
final class SubscriptionManager {
    private(set) var subscriptionStatus: SubscriptionStatus
    private(set) var availableProducts: [Product] = []
    private(set) var isLoadingProducts = false
    private(set) var isPurchasing = false
    private let storeKitEnabled: Bool
    @ObservationIgnored private var transactionListener: Task<Void, Never>?
    @ObservationIgnored private var expiryCheck: Task<Void, Never>?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?

    init(startStoreKit: Bool = true, initialStatus: SubscriptionStatus = .free) {
        subscriptionStatus = initialStatus
        storeKitEnabled = startStoreKit
        guard startStoreKit else { return }

        transactionListener = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                guard let self else { return }
                guard case .verified(let transaction) = result,
                      SubscriptionProducts.allProductIDs.contains(transaction.productID) else { continue }
                await self.refreshStatus()
                await transaction.finish()
            }
        }
        // 离线也先读取 StoreKit 的本机交易，不等待商品请求。
        Task { await refreshStatus() }
    }

    deinit {
        transactionListener?.cancel()
        expiryCheck?.cancel()
    }

    func hasAccess(to feature: PremiumFeature) -> Bool {
        feature == .budgetManagement || hasPremiumAccess
    }

    var hasPremiumAccess: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--premium") { return true }
        #endif
        return subscriptionStatus.isPremium
    }

    func purchase(_ product: Product) async -> PurchaseOutcome {
        guard storeKitEnabled, !isPurchasing, availableProducts.contains(where: { $0.id == product.id }) else {
            return .failed(AppLocalization.string("方案暂不可用，请刷新后重试。"))
        }
        isPurchasing = true
        defer { isPurchasing = false }

        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                guard transaction.productID == product.id, transaction.revocationDate == nil,
                      !transaction.isUpgraded else {
                    return .failed(AppLocalization.string("交易已失效，请检查或恢复购买。"))
                }
                guard await confirmEntitlement() else {
                    // 暂不结束尚未交付的交易，以便 StoreKit 监听器重试。
                    return .failed(AppLocalization.string("暂未确认有效权益，请稍后恢复购买。"))
                }
                await transaction.finish()
                return .success
            case .success(.unverified):
                return .failed(AppLocalization.string("交易验证失败，请稍后恢复购买。"))
            case .userCancelled:
                return .cancelled
            case .pending:
                return .pending
            @unknown default:
                return .failed(AppLocalization.string("暂时无法确认购买结果。"))
            }
        } catch StoreKitError.userCancelled {
            return .cancelled
        } catch {
            return .failed(AppLocalization.string("购买未完成，请检查网络或稍后恢复购买。"))
        }
    }

    func restorePurchases() async -> PurchaseOutcome {
        guard storeKitEnabled, !isPurchasing else { return .failed(AppLocalization.string("暂时无法恢复购买。")) }
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            try await AppStore.sync()
            return await confirmEntitlement() ? .success : .failed(AppLocalization.string("没有找到可恢复的有效购买。"))
        } catch StoreKitError.userCancelled {
            return .cancelled
        } catch {
            return .failed(AppLocalization.string("恢复未完成，请检查网络和 Apple 账户后重试。"))
        }
    }

    // 在购买回调或同步完成的瞬间，currentEntitlements 仍可能是上一个快照。
    private func confirmEntitlement() async -> Bool {
        await refreshStatus()
        for delay in [100, 300, 600] where !subscriptionStatus.isPremium {
            try? await Task.sleep(for: .milliseconds(delay))
            await refreshStatus()
        }
        return subscriptionStatus.isPremium
    }

    func loadProducts() async {
        guard storeKitEnabled, !isLoadingProducts else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            availableProducts = try await Product.products(for: SubscriptionProducts.allProductIDs)
        } catch {
            availableProducts = []
        }
    }

    var monthlyProduct: Product? { availableProducts.first { $0.id == SubscriptionProducts.monthlyID } }
    var yearlyProduct: Product? { availableProducts.first { $0.id == SubscriptionProducts.yearlyID } }
    var lifetimeProduct: Product? { availableProducts.first { $0.id == SubscriptionProducts.lifetimeID } }

    func refreshStatus() async {
        guard storeKitEnabled else { return }
        // 购买、恢复、交易监听和前台刷新可能同时发起。依次取快照，
        // 让每个调用方都等到自己的查询完成，再决定是否进入高级功能。
        let previous = refreshTask
        let next = Task<Void, Never> { [weak self] in
            await previous?.value
            await self?.readEntitlements()
        }
        refreshTask = next
        await next.value
    }

    private func readEntitlements() async {
        var latestExpiry: Date?
        var hasLifetime = false
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.revocationDate == nil, !transaction.isUpgraded else { continue }
            switch transaction.productID {
            case SubscriptionProducts.lifetimeID:
                hasLifetime = true
            case SubscriptionProducts.monthlyID, SubscriptionProducts.yearlyID:
                guard var expiry = transaction.expirationDate else { continue }
                if expiry <= Date(),
                   let status = await transaction.subscriptionStatus,
                   status.state == .inGracePeriod,
                   case .verified(let renewal) = status.renewalInfo,
                   let graceEnd = renewal.gracePeriodExpirationDate {
                    expiry = graceEnd
                }
                if expiry > (latestExpiry ?? .distantPast) { latestExpiry = expiry }
            default:
                continue
            }
        }

        expiryCheck?.cancel()
        if hasLifetime {
            subscriptionStatus = .lifetime
        } else if let expiry = latestExpiry, expiry > Date() {
            subscriptionStatus = .premium(expiresAt: expiry)
            expiryCheck = Task { [weak self] in
                try? await Task.sleep(for: .seconds(max(0, expiry.timeIntervalSinceNow)))
                guard !Task.isCancelled else { return }
                await self?.refreshStatus()
            }
        } else {
            subscriptionStatus = .free
        }
    }
}
