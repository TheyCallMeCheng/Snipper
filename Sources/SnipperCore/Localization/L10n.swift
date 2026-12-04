import Foundation

public enum AppLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case system = "system"
    case english = "en"
    case italian = "it"

    public var id: String { rawValue }

    public func displayTitle(in activeLanguage: AppLanguage) -> String {
        switch self {
        case .system:
            return L10n.string("language.system", language: activeLanguage)
        case .english:
            return "English"
        case .italian:
            return "Italiano"
        }
    }
}

public enum L10n {
    private static let supportedCodes = ["en", "it"]

    public static func string(_ key: String, language: AppLanguage = .system) -> String {
        let code = resolvedLanguageCode(for: language)

        for bundle in searchBundles() {
            if let lprojPath = bundle.path(forResource: code, ofType: "lproj"),
               let localizedBundle = Bundle(path: lprojPath) {
                let value = localizedBundle.localizedString(forKey: key, value: "__MISSING__", table: "Localizable")
                if value != "__MISSING__" {
                    return value
                }
            }
        }

        if code != "en" {
            for bundle in searchBundles() {
                if let lprojPath = bundle.path(forResource: "en", ofType: "lproj"),
                   let fallbackBundle = Bundle(path: lprojPath) {
                    let value = fallbackBundle.localizedString(forKey: key, value: "__MISSING__", table: "Localizable")
                    if value != "__MISSING__" {
                        return value
                    }
                }
            }
        }

        return key
    }

    public static func format(_ key: String, language: AppLanguage = .system, _ args: CVarArg...) -> String {
        let formatString = string(key, language: language)
        return String(format: formatString, locale: locale(for: language), arguments: args)
    }

    public static func locale(for language: AppLanguage) -> Locale {
        Locale(identifier: resolvedLanguageCode(for: language))
    }

    public static func availableLanguageCodes() -> [String] {
        var found = Set<String>()
        for bundle in searchBundles() {
            guard let resourceURL = bundle.resourceURL,
                  let entries = try? FileManager.default.contentsOfDirectory(
                      at: resourceURL,
                      includingPropertiesForKeys: nil
                  ) else {
                continue
            }
            for entry in entries where entry.pathExtension == "lproj" {
                let code = entry.deletingPathExtension().lastPathComponent
                if code != "Base" {
                    found.insert(code)
                }
            }
        }
        return found.sorted()
    }

    public static func resolvedLanguageCode(for language: AppLanguage) -> String {
        switch language {
        case .english:
            return "en"
        case .italian:
            return "it"
        case .system:
            for preferred in Locale.preferredLanguages {
                let normalized = preferred.lowercased()
                for code in supportedCodes where normalized == code || normalized.hasPrefix("\(code)-") || normalized.hasPrefix("\(code)_") {
                    return code
                }
            }
            return "en"
        }
    }

    private static func searchBundles() -> [Bundle] {
        var bundles: [Bundle] = [Bundle.main]
        if let subBundleURL = Bundle.main.resourceURL?.appendingPathComponent("Snipper_SnipperCore.bundle"),
           let subBundle = Bundle(url: subBundleURL) {
            bundles.append(subBundle)
        }
        bundles.append(Bundle.module)
        return bundles
    }
}
