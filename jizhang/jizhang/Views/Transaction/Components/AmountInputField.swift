//
//  AmountInputField.swift
//  jizhang
//
//  Created by Cursor on 2026/1/27.
//

import SwiftUI

/// 金额输入组件 - 使用系统数字键盘
struct AmountInputField: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var amount: Decimal
    @FocusState.Binding var isFocused: Bool
    
    let fontSize: CGFloat
    let currencyCode: String
    
    @State private var textValue: String = ""
    
    init(
        amount: Binding<Decimal>,
        isFocused: FocusState<Bool>.Binding,
        invalidInput: Binding<Bool> = .constant(false),
        fontSize: CGFloat = 56,
        currencyCode: String = "CNY"
    ) {
        self._amount = amount
        self._invalidInput = invalidInput
        self._isFocused = isFocused
        self.fontSize = fontSize
        self.currencyCode = currencyCode
    }
    
    @Binding private var invalidInput: Bool

    var body: some View {
        VStack(spacing: Spacing.xs) {
            HStack(spacing: Spacing.xs) {
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        Text("金额 · \(currencyCode)")
                    } else {
                        Text("请输入金额（\(Locale.current.localizedString(forCurrencyCode: currencyCode) ?? currencyCode) \(currencyCode)）")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if isFocused {
                    if !textValue.isEmpty {
                        Button {
                            invalidInput = false
                            textValue = ""
                            amount = 0
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("清空金额")
                        .accessibilityIdentifier("transaction.amount.clear")
                    }
                    Button {
                        isFocused = false
                    } label: {
                        Image(systemName: "keyboard.chevron.compact.down")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("收起键盘")
                    .accessibilityIdentifier("transaction.amount.done")
                }
            }
            .buttonStyle(.plain)
            .frame(minHeight: 44)

            TextField("0", text: Binding(get: { textValue }, set: updateText))
                .accessibilityLabel("金额")
                .accessibilityIdentifier("transaction.amount")
                .font(.system(size: min(fontSize, 455 / CGFloat(max(1, textValue.count))), weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
                .keyboardType(currencyCode == "JPY" ? .numberPad : .decimalPad)
                .focused($isFocused)
                .frame(minHeight: fontSize * 1.2)
                .onAppear { display(amount) }
                .onChange(of: amount) { _, newAmount in
                    // Quick amounts and repeat can change the binding while the keyboard is open.
                    if AmountEntry.parse(textValue, currencyCode: currencyCode) != newAmount {
                        display(newAmount)
                    }
                }
            if invalidInput {
                Text(currencyCode == "JPY" ? AppLocalization.string("请输入最多 7 位整数。")
                                           : AppLocalization.string("最多输入 7 位整数和 2 位小数。"))
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .padding(.horizontal, Spacing.l)
        .frame(maxWidth: .infinity)
    }

    private func updateText(_ value: String) {
        guard let parsed = AmountEntry.parse(value, currencyCode: currencyCode) else {
            invalidInput = true
            return
        }
        invalidInput = false
        textValue = value.replacingOccurrences(of: ".", with: Locale.current.decimalSeparator ?? ".")
        amount = parsed
    }

    private func display(_ value: Decimal) {
        invalidInput = false
        // Loading an old record must never rewrite or round its stored Decimal.
        textValue = value == 0 ? "" : AmountEntry.editableText(value)
    }
}

// MARK: - Preview

#Preview {
    struct PreviewWrapper: View {
        @State private var amount: Decimal = 0
        @FocusState private var isFocused: Bool
        
        var body: some View {
            VStack(spacing: 20) {
                AmountInputField(
                    amount: $amount,
                    isFocused: $isFocused
                )
                .padding()
                
                Text("当前金额: \(amount as NSDecimalNumber)")
                
                Button("聚焦") {
                    isFocused = true
                }
            }
        }
    }
    
    return PreviewWrapper()
}
