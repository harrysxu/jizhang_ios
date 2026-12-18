import Foundation

enum AmountEntry {
    /// Parse the entire value. Decimal(string:) alone accepts prefixes such as "1" in "1,234".
    nonisolated static func parse(
        _ input: String, currencyCode: String, locale: Locale = .current, integerLimit: Int = 7
    ) -> Decimal? {
        let normalized = input.replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
        let parts = normalized.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= (currencyCode.uppercased() == "JPY" ? 1 : 2),
              parts.first?.count ?? 0 <= integerLimit, parts.count < 2 || parts[1].count <= 2,
              parts.allSatisfy({ $0.allSatisfy { $0.isASCII && $0.isNumber } }) else { return nil }
        if normalized.isEmpty || normalized == "." { return 0 }
        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Keep the exact stored Decimal without thousands separators or display rounding.
    nonisolated static func editableText(_ value: Decimal, locale: Locale = .current) -> String {
        NSDecimalNumber(decimal: value).stringValue
            .replacingOccurrences(of: ".", with: locale.decimalSeparator ?? ".")
    }

    nonisolated static func budget(
        _ input: String, existing: Decimal?, currencyCode: String, locale: Locale = .current
    ) -> Decimal? {
        // Allow an existing high-precision budget to be saved untouched.
        if let existing, editableText(existing, locale: locale) == input { return existing }
        return parse(input, currencyCode: currencyCode, locale: locale, integerLimit: 36)
    }
}
