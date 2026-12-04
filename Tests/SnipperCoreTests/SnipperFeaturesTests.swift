import ApplicationServices
import Carbon.HIToolbox
import Foundation
import SnipperCore

@MainActor
enum SnipperFeaturesTests {
    static let allTests: [(name: String, run: @MainActor () throws -> Void)] = [
        ("SnipperFeaturesTests.defaultSettingsUseControlVAndCmdShift4", defaultSettingsUseControlVAndCmdShift4),
        ("SnipperFeaturesTests.localizationSupportsEnglishAndItalian", localizationSupportsEnglishAndItalian),
        ("SnipperFeaturesTests.cmdShift4MatcherIsExact", cmdShift4MatcherIsExact)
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
}
