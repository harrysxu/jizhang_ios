//
//  CSVExporter.swift
//  jizhang
//
//  Created by Cursor on 2026/1/24.
//

import Foundation

struct CSVExporter {
    
    // MARK: - Export Transactions
    
    /// 导出交易数据为CSV格式字符串
    static func export(transactions: [Transaction]) -> String {
        // 添加 BOM 以支持 Excel 正确识别 UTF-8
        let headers = ["日期", "类型", "分类", "账户", "金额", "备注"]
            .map(AppLocalization.string)
        var csv = "\u{FEFF}" + headers.joined(separator: ",") + "\r\n"
        
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        
        for transaction in transactions.sorted(by: { $0.date > $1.date }) {
            let date = dateFormatter.string(from: transaction.date)
            let type = typeString(for: transaction.type)
            let category = transaction.category?.name ?? AppLocalization.string("未分类")
            let account = getAccountName(for: transaction)
            let amount = amountString(transaction.amount)
            let note = escapeCSV(transaction.note ?? "")
            
            csv += "\(escapeCSV(date)),\(escapeCSV(type)),\(escapeCSV(category)),\(escapeCSV(account)),\(amount),\(note)\r\n"
        }
        
        return csv
    }
    
    /// 导出交易数据为CSV文件，返回文件URL
    static func exportToFile(transactions: [Transaction], fileName: String? = nil) -> URL? {
        let csvContent = export(transactions: transactions)
        
        // 生成文件名
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyyMMdd_HHmmss"
        let timestamp = dateFormatter.string(from: Date())
        let finalFileName = fileName ?? "\(AppLocalization.string("流水导出"))_\(timestamp).csv"
        
        // 获取临时目录
        let tempDirectory = FileManager.default.temporaryDirectory
        let fileURL = tempDirectory.appendingPathComponent(finalFileName.replacingOccurrences(of: "/", with: "_"))
        
        do {
            try csvContent.write(to: fileURL, atomically: true, encoding: .utf8)
            return fileURL
        } catch {
            print("CSV文件写入失败: \(error)")
            return nil
        }
    }
    
    // MARK: - Export Report Summary
    
    /// 导出统计报表数据
    static func exportReport(
        totalIncome: Decimal,
        totalExpense: Decimal,
        netAmount: Decimal,
        categoryData: [CategoryData],
        reportType: ReportType,
        startDate: Date,
        endDate: Date
    ) -> String {
        var csv = "\u{FEFF}"
        
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        // 报表期间
        csv += "\(AppLocalization.string("统计报表"))\r\n"
        let dateRange = dateFormatter.string(from: startDate) + " \(AppLocalization.string("至")) " + dateFormatter.string(from: endDate)
        csv += "\(AppLocalization.string("报表期间")),\(escapeCSV(dateRange))\r\n\r\n"
        
        // 汇总数据
        csv += "\(AppLocalization.string("汇总数据"))\r\n"
        csv += "\(AppLocalization.string("收入")),\(amountString(totalIncome))\r\n"
        csv += "\(AppLocalization.string("支出")),\(amountString(totalExpense))\r\n"
        csv += "\(AppLocalization.string("结余")),\(amountString(netAmount))\r\n\r\n"
        
        // 分类明细
        let reportTypeLabel = AppLocalization.string(reportType == .income ? "收入" : "支出")
        csv += "\(AppLocalization.format("%@分类明细", reportTypeLabel))\r\n"
        csv += "\(["分类", "金额", "占比"].map(AppLocalization.string).joined(separator: ","))\r\n"
        
        for item in categoryData {
            let percentage = String(format: "%.1f%%", locale: Locale(identifier: "en_US_POSIX"), item.percentage * 100)
            csv += "\(escapeCSV(item.name)),\(amountString(item.amount)),\(percentage)\r\n"
        }
        
        return csv
    }
    
    /// 导出统计报表为文件
    static func exportReportToFile(
        totalIncome: Decimal,
        totalExpense: Decimal,
        netAmount: Decimal,
        categoryData: [CategoryData],
        reportType: ReportType,
        startDate: Date,
        endDate: Date,
        fileName: String? = nil
    ) -> URL? {
        let csvContent = exportReport(
            totalIncome: totalIncome,
            totalExpense: totalExpense,
            netAmount: netAmount,
            categoryData: categoryData,
            reportType: reportType,
            startDate: startDate,
            endDate: endDate
        )
        
        // 生成文件名
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyyMMdd_HHmmss"
        let timestamp = dateFormatter.string(from: Date())
        let finalFileName = fileName ?? "\(AppLocalization.string("统计报表"))_\(timestamp).csv"
        
        // 获取临时目录
        let tempDirectory = FileManager.default.temporaryDirectory
        let fileURL = tempDirectory.appendingPathComponent(finalFileName.replacingOccurrences(of: "/", with: "_"))
        
        do {
            try csvContent.write(to: fileURL, atomically: true, encoding: .utf8)
            return fileURL
        } catch {
            print("CSV文件写入失败: \(error)")
            return nil
        }
    }
    
    // MARK: - Private Methods
    
    private static func typeString(for type: TransactionType) -> String {
        switch type {
        case .expense:
            return AppLocalization.string("支出")
        case .income:
            return AppLocalization.string("收入")
        case .transfer:
            return AppLocalization.string("转账")
        case .adjustment:
            return AppLocalization.string("调整")
        }
    }
    
    private static func getAccountName(for transaction: Transaction) -> String {
        switch transaction.type {
        case .expense:
            return transaction.fromAccount?.name ?? AppLocalization.string("未知账户")
        case .income:
            return (transaction.toAccount ?? transaction.fromAccount)?.name ?? AppLocalization.string("未知账户")
        case .transfer:
            let from = transaction.fromAccount?.name ?? AppLocalization.string("未知")
            let to = transaction.toAccount?.name ?? AppLocalization.string("未知")
            return "\(from) → \(to)"
        case .adjustment:
            return (transaction.toAccount ?? transaction.fromAccount)?.name ?? AppLocalization.string("未知账户")
        }
    }
    
    private static func escapeCSV(_ string: String) -> String {
        let protected = protectFromFormulaInjection(string)
        if protected.contains(",") || protected.contains("\"") ||
            protected.contains("\n") || protected.contains("\r") {
            let escaped = protected.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return protected
    }

    private static func protectFromFormulaInjection(_ string: String) -> String {
        guard let first = string.drop(while: { $0 == " " }).first,
              "=+-@\t\r".contains(first) else {
            return string
        }
        return "'" + string
    }

    private static func amountString(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: amount as NSDecimalNumber) ?? "0.00"
    }
}
