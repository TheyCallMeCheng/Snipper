import ApplicationServices
import Carbon.HIToolbox
import Foundation
import SnipperCore

@MainActor
enum SnipperFeaturesTests {
    static let allTests: [(name: String, run: @MainActor () throws -> Void)] = [
        ("SnipperFeaturesTests.defaultSettingsUseControlVAndCmdShift4", defaultSettingsUseControlVAndCmdShift4),
        ("SnipperFeaturesTests.localizationSupportsEnglishAndItalian", localizationSupportsEnglishAndItalian),
        ("SnipperFeaturesTests.cmdShift4MatcherIsExact", cmdShift4MatcherIsExact),
        ("SnipperFeaturesTests.versionComparisonWorks", versionComparisonWorks),
        ("SnipperFeaturesTests.gitHubReleaseJSONParsing", gitHubReleaseJSONParsing),
        ("SnipperFeaturesTests.checkUpdatesOnLaunchDefaultsTrue", checkUpdatesOnLaunchDefaultsTrue)
    ]

    static func defaultSettingsUseControlVAndCmdShift4() throws {
        let suiteName = "SnipperFeaturesTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }

        let settings = AppSettings(defaults: defaults)
        try expect(settings.hotkeyPreset == .controlV, "Default hotkey must be Ctrl+V")
        try expect(settings.hotkeyPreset.displayTitle == "⌃V", "Default hotkey display title must be ⌃V")
        try expect(settings.snipHotkeyPreset == .controlShiftS, "Default secondary snip hotkey must be ⌃⇧S")
        try expect(settings.interceptCmdShift4 == true, "Cmd+Shift+4 interception must be enabled by default")
        try expect(settings.language == .system, "Default language must be System")
    }

    static func localizationSupportsEnglishAndItalian() throws {
        let codes = L10n.availableLanguageCodes()
        try expect(codes.contains("en"), "English localization must be bundled")
        try expect(codes.contains("it"), "Italian localization must be bundled")

        try expect(L10n.string("tab.clipboard", language: .english) == "Clipboard", "English tab.clipboard mismatch")
        try expect(L10n.string("tab.clipboard", language: .italian) == "Appunti", "Italian tab.clipboard mismatch")
        try expect(L10n.string("action.clear_all", language: .english) == "Clear all", "English clear_all mismatch")
        try expect(L10n.string("action.clear_all", language: .italian) == "Cancella tutto", "Italian clear_all mismatch")
    }

    static func cmdShift4MatcherIsExact() throws {
        let key4 = Int64(kVK_ANSI_4)
        let keyS = Int64(kVK_ANSI_S)

        try expect(
            ScreenshotShortcutInterceptor.isCmdShift4(keyCode: key4, flags: [.maskCommand, .maskShift]),
            "Exact Cmd+Shift+4 must match"
        )
        try expect(
            !ScreenshotShortcutInterceptor.isCmdShift4(keyCode: key4, flags: [.maskCommand, .maskShift, .maskControl]),
            "Cmd+Ctrl+Shift+4 must not be intercepted"
        )
        try expect(
            !ScreenshotShortcutInterceptor.isCmdShift4(keyCode: key4, flags: [.maskCommand, .maskShift, .maskAlternate]),
            "Cmd+Opt+Shift+4 must not be intercepted"
        )
        try expect(
            !ScreenshotShortcutInterceptor.isCmdShift4(keyCode: key4, flags: [.maskCommand]),
            "Cmd+4 must not match"
        )
        try expect(
            !ScreenshotShortcutInterceptor.isCmdShift4(keyCode: keyS, flags: [.maskCommand, .maskShift]),
            "Cmd+Shift+S must not match Cmd+Shift+4"
        )
    }

    static func versionComparisonWorks() throws {
        try expect(VersionComparator.normalize("v1.2.3") == "1.2.3", "Should strip leading v")
        try expect(VersionComparator.isNewer("v1.0.1", than: "1.0.0"), "Patch bump must be newer")
        try expect(VersionComparator.isNewer("1.1.0", than: "1.0.9"), "Minor bump must be newer")
        try expect(VersionComparator.isNewer("2.0", than: "1.9.9"), "Major bump must be newer")
        try expect(!VersionComparator.isNewer("1.0.0", than: "1.0.0"), "Same version must not be newer")
        try expect(!VersionComparator.isNewer("0.9.9", than: "1.0.0"), "Older version must not be newer")
    }

    static func gitHubReleaseJSONParsing() throws {
        let json = """
        {
          "tag_name": "v1.2.0",
          "body": "Bug fixes and improvements.",
          "html_url": "https://github.com/TheyCallMeCheng/Snipper/releases/tag/v1.2.0",
          "assets": [
            {
              "name": "Snipper-1.2.0-arm64.dmg",
              "browser_download_url": "https://github.com/TheyCallMeCheng/Snipper/releases/download/v1.2.0/Snipper-1.2.0-arm64.dmg"
            },
            {
              "name": "Snipper-1.2.0-arm64.zip",
              "browser_download_url": "https://github.com/TheyCallMeCheng/Snipper/releases/download/v1.2.0/Snipper-1.2.0-arm64.zip"
            }
          ]
        }
        """
        let release = try UpdateService.parseGitHubReleaseJSON(Data(json.utf8))
        try expect(release.version == "1.2.0", "Parsed version mismatch")
        try expect(release.tagName == "v1.2.0", "Parsed tagName mismatch")
        try expect(release.htmlURL.absoluteString.hasSuffix("/v1.2.0"), "Parsed htmlURL mismatch")
        try expect(release.zipAssetURL?.lastPathComponent == "Snipper-1.2.0-arm64.zip", "Parsed zip asset mismatch")
        try expect(release.dmgAssetURL?.lastPathComponent == "Snipper-1.2.0-arm64.dmg", "Parsed dmg asset mismatch")
    }

    static func checkUpdatesOnLaunchDefaultsTrue() throws {
        let suiteName = "SnipperFeaturesTests.updates.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }

        let settings = AppSettings(defaults: defaults)
        try expect(settings.checkUpdatesOnLaunch == true, "checkUpdatesOnLaunch must default to true")
    }
}
