//
//  AmountDisplay.swift
//  jizhang
//
//  Created by Cursor on 2026/1/24.
//

import SwiftUI

/// 金额显示组件
struct AmountDisplay: View {
    @Binding var amount: Decimal
    let fontSize: CGFloat
    let isLargeDisplay: Bool
    let showCurrency: Bool
    let currencyCode: String
    
    init(
        amount: Binding<Decimal>,
        fontSize: CGFloat = 56,
        isLargeDisplay: Bool = true,
        showCurrency: Bool = true,
        currencyCode: String = "CNY"
    ) {
        self._amount = amount
        self.fontSize = fontSize
        self.isLargeDisplay = isLargeDisplay
        self.showCurrency = showCurrency
        self.currencyCode = currencyCode
    }
    
    var body: some View {
        Text(formattedAmount)
            .font(.system(size: fontSize, weight: .bold, design: .rounded))
            .foregroundColor(.primary)
            .monospacedDigit()
            .minimumScaleFactor(0.5)
            .lineLimit(1)
        .frame(maxWidth: .infinity)
    }
    
    private var formattedAmount: String {
        guard showCurrency else {
            let formatter = NumberFormatter()
            formatter.numberStyle = .decimal
            formatter.locale = .current
            formatter.minimumFractionDigits = isLargeDisplay ? 2 : 0
            formatter.maximumFractionDigits = 2
            return formatter.string(from: amount as NSDecimalNumber) ?? "0"
        }
        return amount.toCurrencyString(currencyCode: currencyCode)
    }
}

#Preview {
    VStack {
        AmountDisplay(amount: .constant(0))
        AmountDisplay(amount: .constant(123.45))
        AmountDisplay(amount: .constant(12345.67))
    }
}
