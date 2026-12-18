import SwiftUI

/// 同时说明账户数与本月流水，避免窄屏上把短标签逐字挤成一列。
struct LedgerActivitySummary: View {
    let ledger: Ledger

    var body: some View {
        let accounts = Text("\(ledger.activeAccountsCount) 个账户")
        let entries = Text("本月 \(ledger.thisMonthTransactionCount) 笔交易")
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                accounts
                Text("•").accessibilityHidden(true)
                entries
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 2) {
                accounts
                entries
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
