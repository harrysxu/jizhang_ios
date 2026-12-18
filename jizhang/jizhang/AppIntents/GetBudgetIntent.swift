//
//  GetBudgetIntent.swift
//  jizhang
//
//  Created by Cursor on 2026/1/24.
//

import AppIntents
import Foundation
import SwiftData

/// 查询预算Intent
@available(iOS 16.0, *)
struct GetBudgetIntent: AppIntent {
    static var title: LocalizedStringResource = "查询本月预算"
    static var description: IntentDescription = IntentDescription("查询本月预算使用情况")
    
    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let result = try ModelContainerFactory().makeContainer(mode: .production)
        let context = result.container.mainContext
        
        // 2. 获取当前账本
        guard let ledger = try await getCurrentLedger(
            context: context,
            appGroupIdentifier: AppConstants.appGroupIdentifier
        ) else {
            throw IntentError.noLedger
        }
        
        let now = Date()
        let summary = try BudgetCalculator(modelContext: context)
            .summary(ledgerID: ledger.id, at: now)
        
        // 5. 构建响应
        let message = Self.response(summary, currencyCode: ledger.currencyCode)
        let dialog = IntentDialog(stringLiteral: message)
        
        return .result(value: message, dialog: dialog)
    }
    
    static func response(_ summary: BudgetSummary, currencyCode: String) -> String {
        guard summary.totalBudget > 0 else { return AppLocalization.string("当前没有生效中的预算") }
        let amount = abs(summary.remaining).toCurrencyString(currencyCode: currencyCode)
        let percentage = summary.progress.formatted(.percent.precision(.fractionLength(0)))
        if summary.remaining >= 0 {
            return AppLocalization.format("本月预算还剩 %@，已使用%@", amount, percentage)
        }
        return AppLocalization.format("本月预算已超支 %@，使用了%@", amount, percentage)
    }

    // MARK: - Helper Methods
    
    private func getCurrentLedger(context: ModelContext, appGroupIdentifier: String) async throws -> Ledger? {
        let sharedDefaults = UserDefaults(suiteName: appGroupIdentifier)
        
        if let ledgerIdString = sharedDefaults?.string(forKey: "currentLedgerId"),
           let ledgerId = UUID(uuidString: ledgerIdString) {
            let descriptor = FetchDescriptor<Ledger>(
                predicate: #Predicate { $0.id == ledgerId }
            )
            return try context.fetch(descriptor).first
        }
        
        let descriptor = FetchDescriptor<Ledger>(
            predicate: #Predicate { !$0.isArchived },
            sortBy: [SortDescriptor(\.createdAt, order: .forward)]
        )
        return try context.fetch(descriptor).first
    }
    
}
