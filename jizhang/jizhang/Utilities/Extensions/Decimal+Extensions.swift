//
//  Decimal+Extensions.swift
//  jizhang
//

import Foundation

extension Decimal {
    /// Formats using the ledger's ISO 4217 currency and the current interface locale.
    /// Machine-readable exports must continue to use their own fixed formatters.
    func toCurrencyString(
        currencyCode: String = "CNY",
        showSymbol: Bool = true,
        locale: Locale = .current
    ) -> String {
        let code = currencyCode.uppercased()
        if showSymbol {
            return formatted(.currency(code: code).locale(locale))
        }

        return formatted(.number.precision(.fractionLength(0...2)).locale(locale))
    }

    /// Keeps the full value so a compact display never hides ledger-currency precision.
    func toCompactCurrencyString(currencyCode: String = "CNY", locale: Locale = .current) -> String {
        toCurrencyString(currencyCode: currencyCode, locale: locale)
    }

    func formatAmount(
        isMainAmount: Bool = false,
        currencyCode: String = "CNY",
        locale: Locale = .current
    ) -> String {
        toCurrencyString(currencyCode: currencyCode, locale: locale)
    }

    func formatSummaryAmount(currencyCode: String = "CNY", locale: Locale = .current) -> String {
        toCurrencyString(currencyCode: currencyCode, locale: locale)
    }
}
