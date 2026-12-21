import Foundation

/// Runtime localization for strings returned from models and services.
/// SwiftUI localizes static `Text` literals automatically, but computed `String` values need an explicit lookup.
enum AppLocalization {
    nonisolated static func string(_ key: String) -> String {
        NSLocalizedString(key, tableName: "Localizable", bundle: .main, value: key, comment: "")
    }

    nonisolated static func format(_ key: String, _ arguments: CVarArg...) -> String {
        let localizedFormat = NSLocalizedString(key, tableName: "Localizable", bundle: .main, value: key, comment: "")
        return String(format: localizedFormat, locale: Locale.current, arguments: arguments)
    }

    /// Seed names are stored in the creation language. Include the source name
    /// and English even if the current app language has since changed.
    static func seedNames(for key: String) -> Set<String> {
        var names: Set<String> = [key]
        if let path = Bundle.main.path(forResource: "en", ofType: "lproj"),
           let english = Bundle(path: path) {
            names.insert(english.localizedString(forKey: key, value: key, table: nil))
        }
        return names
    }
}

/// Match legal documents to the language chosen by the app, independently of the region.
enum AppLegalLinks {
    private static var useEnglish: Bool {
        Bundle.main.preferredLocalizations.first?.hasPrefix("en") == true
    }

    static var website: URL {
        useEnglish
            ? URL(string: "https://harrysxu.github.io/show-pages/jizhang-ios/index.en.html")!
            : URL(string: "https://harrysxu.github.io/show-pages/jizhang-ios/")!
    }

    static var privacy: URL {
        useEnglish
            ? URL(string: "https://harrysxu.github.io/show-pages/jizhang-ios/pages/privacy-policy.en.html")!
            : URL(string: "https://harrysxu.github.io/show-pages/jizhang-ios/pages/privacy-policy.html")!
    }

    static var terms: URL {
        useEnglish
            ? URL(string: "https://harrysxu.github.io/show-pages/jizhang-ios/pages/terms-of-service.en.html")!
            : URL(string: "https://harrysxu.github.io/show-pages/jizhang-ios/pages/terms-of-service.html")!
    }
}
