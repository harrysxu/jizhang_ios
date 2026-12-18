import XCTest
@testable import jizhang

final class LocaleFormattingTests: XCTestCase {
    func testCurrencyFormattingUsesLedgerCurrencyAndLocale() {
        let amount = Decimal(string: "1234.5")!

        let usd = amount.toCurrencyString(currencyCode: "USD", locale: Locale(identifier: "en_US"))
        XCTAssertTrue(usd.contains("$"))
        XCTAssertTrue(usd.contains("1,234.50"))

        let cny = amount.toCurrencyString(currencyCode: "CNY", locale: Locale(identifier: "zh_CN"))
        XCTAssertTrue(cny.contains("¥"))
        XCTAssertTrue(cny.contains("1,234.50"))

        let eur = amount.toCurrencyString(currencyCode: "EUR", locale: Locale(identifier: "de_DE"))
        XCTAssertTrue(eur.contains("€"))
        XCTAssertTrue(eur.contains("1.234,50"))

        let jpy = amount.toCurrencyString(currencyCode: "JPY", locale: Locale(identifier: "ja_JP"))
        XCTAssertTrue(jpy.contains("¥"))
        XCTAssertFalse(jpy.contains(".50"))

        let hkd = amount.toCurrencyString(currencyCode: "HKD", locale: Locale(identifier: "en_US"))
        XCTAssertTrue(hkd.contains("HK$"))
        XCTAssertTrue(hkd.contains("1,234.50"))
    }

    func testCurrencyCanBeOmittedWithoutChangingLocalizedDigits() {
        let amount = Decimal(string: "1234.5")!
        let formatted = amount.toCurrencyString(
            currencyCode: "EUR",
            showSymbol: false,
            locale: Locale(identifier: "de_DE")
        )

        XCTAssertEqual(formatted, "1.234,5")
    }

    func testDateFormattingUsesProvidedLocale() {
        let date = ISO8601DateFormatter().date(from: "2026-12-16T12:00:00Z")!
        let english = date.toString(format: "MMM d", locale: Locale(identifier: "en_US"))
        let chinese = date.toString(format: "MMM d", locale: Locale(identifier: "zh_CN"))

        XCTAssertTrue(english.contains("Dec"))
        XCTAssertTrue(chinese.contains("12月"))
    }
    func testAmountEntryPreservesPrecisionAndRejectsTruncation() {
        let us = Locale(identifier: "en_US")
        let de = Locale(identifier: "de_DE")
        for code in ["USD", "CNY", "HKD", "EUR"] {
            let maximum = Decimal(999999999) / 100
            XCTAssertEqual(AmountEntry.parse("9999999.99", currencyCode: code, locale: us), maximum)
            XCTAssertEqual(AmountEntry.parse("9999999,99", currencyCode: code, locale: de), maximum)
            XCTAssertEqual(AmountEntry.parse(".5", currencyCode: code, locale: us), 0.5)
            for value in ["10000000", "1.001", "1.1.1", "1,234", "-5", "12abc"] {
                XCTAssertNil(AmountEntry.parse(value, currencyCode: code, locale: us))
            }
        }
        XCTAssertEqual(AmountEntry.parse("9999999", currencyCode: "JPY", locale: us), 9999999)
        XCTAssertNil(AmountEntry.parse("12.5", currencyCode: "JPY", locale: us))
    }

    func testBudgetRoundTripNeverParsesOnlyTheLeadingDigits() {
        let de = Locale(identifier: "de_DE")
        let us = Locale(identifier: "en_US")
        let amount = Decimal(123456789) / 100
        XCTAssertEqual(AmountEntry.editableText(amount, locale: de), "1234567,89")
        XCTAssertEqual(AmountEntry.budget("1234567,89", existing: nil, currencyCode: "EUR", locale: de), amount)
        XCTAssertEqual(AmountEntry.budget("1234567.89", existing: nil, currencyCode: "USD", locale: us), amount)
        XCTAssertNil(AmountEntry.budget("1,234.56", existing: nil, currencyCode: "USD", locale: us))
        XCTAssertNil(AmountEntry.budget("1234,56x", existing: nil, currencyCode: "EUR", locale: de))
        XCTAssertNil(AmountEntry.budget("12.34", existing: nil, currencyCode: "JPY", locale: us))
        let legacy = Decimal(12345678) / 1000
        XCTAssertEqual(AmountEntry.budget("12345.678", existing: legacy, currencyCode: "JPY", locale: us), legacy)
    }
}
