/// 默认、归档和同步得到的账本都计入总数。只限制新增，不限制访问原有账本。
struct LedgerAccess {
    static let freeLimit = 3
    let count: Int
    let isPremium: Bool

    var canCreate: Bool { isPremium || count < Self.freeLimit }
    var canExportBackup: Bool { isPremium || count > Self.freeLimit }

    var summary: String {
        if isPremium { return AppLocalization.string("高级版可不限量创建账本") }
        if count > Self.freeLimit {
            return AppLocalization.format(
                "已有 %lld 个账本，均可继续使用，也可在设置中逐本导出备份。新建更多账本需要高级版。",
                count
            )
        }
        if canCreate {
            return AppLocalization.format("免费版已用 %lld/%lld 个账本，含默认和归档账本。", count, Self.freeLimit)
        }
        return AppLocalization.format(
            "免费版已用 %lld/%lld 个账本，含默认和归档账本。新建更多账本需要高级版。", count, Self.freeLimit
        )
    }
}

extension SubscriptionManager {
    func ledgerAccess(count: Int) -> LedgerAccess {
        LedgerAccess(count: count, isPremium: hasPremiumAccess)
    }
}
