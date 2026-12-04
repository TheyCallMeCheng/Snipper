import Carbon.HIToolbox
import Combine
import Foundation

public enum HotkeyPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case controlV
    case fnTap
    case optionCommandV
    case controlCommandV
    case controlShiftV
    case optionShiftV

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .fnTap: return "🌐 fn"
        case .controlV: return "⌃V"
        case .optionCommandV: return "⌥⌘V"
        case .controlCommandV: return "⌃⌘V"
        case .controlShiftV: return "⌃⇧V"
        case .optionShiftV: return "⌥⇧V"
        }
    }

    public var usesEventTap: Bool {
        self == .fnTap
    }

    public var keyCode: UInt32? {
        switch self {
        case .fnTap:
            return nil
        case .controlV, .optionCommandV, .controlCommandV, .controlShiftV, .optionShiftV:
            return UInt32(kVK_ANSI_V)
        }
    }

    public var carbonModifiers: UInt32? {
        switch self {
        case .fnTap:
            return nil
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

@MainActor
public final class AppSettings: ObservableObject {
    public static let availableHistoryLimits = [25, 50, 100, 200]

    private enum Keys {
        static let language = "snipper.language"
        static let hotkeyPreset = "snipper.hotkeyPreset"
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
