import Carbon.HIToolbox
import Combine
import Foundation

public enum HotkeyPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case controlV
    case optionCommandV
    case controlCommandV
    case controlShiftV
    case optionShiftV

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .controlV: return "⌃V"
        case .optionCommandV: return "⌥⌘V"
        case .controlCommandV: return "⌃⌘V"
        case .controlShiftV: return "⌃⇧V"
        case .optionShiftV: return "⌥⇧V"
        }
    }

    public var keyCode: UInt32 {
        UInt32(kVK_ANSI_V)
    }

    public var carbonModifiers: UInt32 {
        switch self {
        case .controlV:
            return UInt32(controlKey)
        case .optionCommandV:
            return UInt32(optionKey | cmdKey)
        case .controlCommandV:
            return UInt32(controlKey | cmdKey)
        case .controlShiftV:
            return UInt32(controlKey | shiftKey)
        case .optionShiftV:
            return UInt32(optionKey | shiftKey)
        }
    }
}

public enum SnipHotkeyPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case controlShiftS
    case optionShiftS
    case controlShift4
    case disabled

    public var id: String { rawValue }

    public func displayTitle(language: AppLanguage = .system) -> String {
        switch self {
        case .controlShiftS: return "⌃⇧S"
        case .optionShiftS: return "⌥⇧S"
        case .controlShift4: return "⌃⇧4"
        case .disabled: return L10n.string("settings.shortcut_disabled", language: language)
        }
    }

    public var keyCode: UInt32? {
        switch self {
        case .controlShiftS, .optionShiftS:
            return UInt32(kVK_ANSI_S)
        case .controlShift4:
            return UInt32(kVK_ANSI_4)
        case .disabled:
            return nil
        }
    }

    public var carbonModifiers: UInt32? {
        switch self {
        case .controlShiftS, .controlShift4:
            return UInt32(controlKey | shiftKey)
        case .optionShiftS:
            return UInt32(optionKey | shiftKey)
        case .disabled:
            return nil
        }
    }
}

@MainActor
public final class AppSettings: ObservableObject {
    public static let availableHistoryLimits = [25, 50, 100, 200]

    private enum Keys {
        static let language = "snipper.language"
        static let hotkeyPreset = "snipper.hotkeyPreset"
        static let snipHotkeyPreset = "snipper.snipHotkeyPreset"
        static let interceptCmdShift4 = "snipper.interceptCmdShift4"
        static let maxUnpinnedItems = "snipper.maxUnpinnedItems"
        static let persistUnpinnedOnRestart = "snipper.persistUnpinnedOnRestart"
        static let isRecordingPaused = "snipper.isRecordingPaused"
        static let autoPasteEnabled = "snipper.autoPasteEnabled"
        static let checkUpdatesOnLaunch = "snipper.checkUpdatesOnLaunch"
    }

    private let defaults: UserDefaults

    @Published public var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: Keys.language)
        }
    }

    @Published public var hotkeyPreset: HotkeyPreset {
        didSet {
            defaults.set(hotkeyPreset.rawValue, forKey: Keys.hotkeyPreset)
        }
    }

    @Published public var snipHotkeyPreset: SnipHotkeyPreset {
        didSet {
            defaults.set(snipHotkeyPreset.rawValue, forKey: Keys.snipHotkeyPreset)
        }
    }

    @Published public var interceptCmdShift4: Bool {
        didSet {
            defaults.set(interceptCmdShift4, forKey: Keys.interceptCmdShift4)
        }
    }

    @Published public var maxUnpinnedItems: Int {
        didSet {
            defaults.set(maxUnpinnedItems, forKey: Keys.maxUnpinnedItems)
        }
    }

    @Published public var persistUnpinnedOnRestart: Bool {
        didSet {
            defaults.set(persistUnpinnedOnRestart, forKey: Keys.persistUnpinnedOnRestart)
        }
    }

    @Published public var isRecordingPaused: Bool {
        didSet {
            defaults.set(isRecordingPaused, forKey: Keys.isRecordingPaused)
        }
    }

    @Published public var autoPasteEnabled: Bool {
        didSet {
            defaults.set(autoPasteEnabled, forKey: Keys.autoPasteEnabled)
        }
    }

    @Published public var checkUpdatesOnLaunch: Bool {
        didSet {
            defaults.set(checkUpdatesOnLaunch, forKey: Keys.checkUpdatesOnLaunch)
        }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let rawLang = defaults.string(forKey: Keys.language),
           let parsedLang = AppLanguage(rawValue: rawLang) {
            self.language = parsedLang
        } else {
            self.language = .system
        }

        if let rawPreset = defaults.string(forKey: Keys.hotkeyPreset),
           let parsed = HotkeyPreset(rawValue: rawPreset) {
            self.hotkeyPreset = parsed
        } else {
            self.hotkeyPreset = .controlV
        }

        if let rawSnip = defaults.string(forKey: Keys.snipHotkeyPreset),
           let parsedSnip = SnipHotkeyPreset(rawValue: rawSnip) {
            self.snipHotkeyPreset = parsedSnip
        } else {
            self.snipHotkeyPreset = .controlShiftS
        }

        if defaults.object(forKey: Keys.interceptCmdShift4) != nil {
            self.interceptCmdShift4 = defaults.bool(forKey: Keys.interceptCmdShift4)
        } else {
            self.interceptCmdShift4 = true
        }

        let storedLimit = defaults.integer(forKey: Keys.maxUnpinnedItems)
        self.maxUnpinnedItems = storedLimit > 0 ? storedLimit : 25

        if defaults.object(forKey: Keys.persistUnpinnedOnRestart) != nil {
            self.persistUnpinnedOnRestart = defaults.bool(forKey: Keys.persistUnpinnedOnRestart)
        } else {
            self.persistUnpinnedOnRestart = true
        }

        if defaults.object(forKey: Keys.isRecordingPaused) != nil {
            self.isRecordingPaused = defaults.bool(forKey: Keys.isRecordingPaused)
        } else {
            self.isRecordingPaused = false
        }

        if defaults.object(forKey: Keys.autoPasteEnabled) != nil {
            self.autoPasteEnabled = defaults.bool(forKey: Keys.autoPasteEnabled)
        } else {
            self.autoPasteEnabled = true
        }

        if defaults.object(forKey: Keys.checkUpdatesOnLaunch) != nil {
            self.checkUpdatesOnLaunch = defaults.bool(forKey: Keys.checkUpdatesOnLaunch)
        } else {
            self.checkUpdatesOnLaunch = true
        }
    }
}
