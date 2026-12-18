//
//  ReportPeriodPicker.swift
//  jizhang
//
//  Created by Cursor on 2026/1/26.
//

import SwiftUI

// MARK: - Report Period

/// 报表周期
enum ReportPeriod: String, CaseIterable {
    case week = "按周"
    case month = "按月"
    case year = "按年"
    
    var displayName: String {
        AppLocalization.string(rawValue)
    }

    /// 现有图表与 CSV 使用闭区间，取下一周期起点之前最后一个可表示的时刻。
    func range(containing date: Date, calendar: Calendar = .current) -> (start: Date, end: Date) {
        let unit: Calendar.Component
        switch self {
        case .week: unit = .weekOfYear
        case .month: unit = .month
        case .year: unit = .year
        }
        guard let interval = calendar.dateInterval(of: unit, for: date) else { return (date, date) }
        return (interval.start, Date(timeIntervalSinceReferenceDate: interval.end.timeIntervalSinceReferenceDate.nextDown))
    }
}

// MARK: - Report Period Picker

/// 报表周期选择器 (参考UI样式: 周/月/年三段式)
struct ReportPeriodPicker: View {
    
    // MARK: - Properties
    
    @Binding var selectedPeriod: ReportPeriod
    @Binding var selectedDate: Date
    
    // MARK: - Body
    
    var body: some View {
        VStack(spacing: Spacing.m) {
            // 周期选择器
            Picker("周期", selection: $selectedPeriod) {
                ForEach(ReportPeriod.allCases, id: \.self) { period in
                    Text(period.displayName).tag(period)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, Spacing.m)
            
            // 日期导航
            HStack {
                Button(action: moveToPrevious) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("上个周期")
                
                Spacer()
                
                Text(formattedDateRange)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                
                Spacer()
                
                Button(action: moveToNext) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("下个周期")
            }
            .padding(.horizontal, Spacing.m)
        }
    }
    
    // MARK: - Computed Properties
    
    /// 格式化日期范围显示
    private var formattedDateRange: String {
        switch selectedPeriod {
        case .week:
            let range = selectedPeriod.range(containing: selectedDate)
            let formatter = DateIntervalFormatter()
            formatter.locale = .current
            formatter.dateTemplate = "yMMMd"
            return formatter.string(from: range.start, to: range.end)
        case .month:
            return selectedDate.formatted(.dateTime.year().month(.wide))
        case .year:
            return selectedDate.formatted(.dateTime.year())
        }
    }

    /// 获取当前选择的日期范围
    var dateRange: (start: Date, end: Date) {
        selectedPeriod.range(containing: selectedDate)
    }

    // MARK: - Methods
    
    /// 移动到上一个周期
    private func moveToPrevious() {
        let calendar = Calendar.current
        
        switch selectedPeriod {
        case .week:
            if let newDate = calendar.date(byAdding: .weekOfYear, value: -1, to: selectedDate) {
                withAnimation {
                    selectedDate = newDate
                }
            }
        case .month:
            if let newDate = calendar.date(byAdding: .month, value: -1, to: selectedDate) {
                withAnimation {
                    selectedDate = newDate
                }
            }
        case .year:
            if let newDate = calendar.date(byAdding: .year, value: -1, to: selectedDate) {
                withAnimation {
                    selectedDate = newDate
                }
            }
        }
    }
    
    /// 移动到下一个周期
    private func moveToNext() {
        let calendar = Calendar.current
        
        switch selectedPeriod {
        case .week:
            if let newDate = calendar.date(byAdding: .weekOfYear, value: 1, to: selectedDate) {
                withAnimation {
                    selectedDate = newDate
                }
            }
        case .month:
            if let newDate = calendar.date(byAdding: .month, value: 1, to: selectedDate) {
                withAnimation {
                    selectedDate = newDate
                }
            }
        case .year:
            if let newDate = calendar.date(byAdding: .year, value: 1, to: selectedDate) {
                withAnimation {
                    selectedDate = newDate
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    @Previewable @State var period: ReportPeriod = .month
    @Previewable @State var date = Date()
    
    VStack {
        ReportPeriodPicker(selectedPeriod: $period, selectedDate: $date)
        
        Spacer()
        
        VStack(alignment: .leading, spacing: 8) {
            Text("选中周期: \(period.displayName)")
            Text("日期范围:")
            let range = ReportPeriodPicker(selectedPeriod: $period, selectedDate: $date).dateRange
            Text("开始: \(range.start.formatted(date: .abbreviated, time: .omitted))")
            Text("结束: \(range.end.formatted(date: .abbreviated, time: .omitted))")
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .padding()
    }
}
