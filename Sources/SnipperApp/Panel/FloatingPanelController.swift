import AppKit
import ApplicationServices
import Carbon.HIToolbox
import SnipperCore
import SwiftUI

public enum PanelTab: String, CaseIterable, Identifiable {
    case clipboard
    case emoji
    case kaomoji
    case symbols

    public var id: String { rawValue }

    public func title(language: AppLanguage) -> String {
        switch self {
        case .clipboard: return L10n.string("tab.clipboard", language: language)
        case .emoji: return L10n.string("tab.emoji", language: language)
        case .kaomoji: return L10n.string("tab.kaomoji", language: language)
        case .symbols: return L10n.string("tab.symbols", language: language)
        }
    }
}

@MainActor
public final class PanelViewModel: ObservableObject {
    @Published public var activeTab: PanelTab = .clipboard
    @Published public var selectedIndex: Int = 0
    @Published public var searchQuery: String = ""
    @Published public var showSettings: Bool = false
    @Published public var isAccessibilityTrusted: Bool = PasteService.isAccessibilityTrusted()
    @Published public var dismissedAccessibilityBanner: Bool = false
    @Published public var toastMessage: String?

    private var toastClearWorkItem: DispatchWorkItem?

    public func refreshAccessibilityStatus() {
        isAccessibilityTrusted = PasteService.isAccessibilityTrusted()
    }

    public func showToast(_ message: String) {
        toastClearWorkItem?.cancel()
        toastMessage = message
        let workItem = DispatchWorkItem { [weak self] in
            self?.toastMessage = nil
        }
        toastClearWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: workItem)
    }
}

private final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
public final class FloatingPanelController {
    private static let panelSize = NSSize(width: 360, height: 468)

    private let store: ClipboardStore
    private let settings: AppSettings
    private let monitor: PasteboardMonitor
    private let pasteService: PasteService
    private let recents: RecentPickerStore
    private let eventTapManager: EventTapManager
    private let updateService: UpdateService
    private let launchAtLoginService: LaunchAtLoginService
    public let viewModel: PanelViewModel
    private let onSnipArea: () -> Void
    private let onShortcutsChanged: () -> Void
    private let onRecheckAccessibility: () -> Void

    private var panel: FloatingPanel?
    private var previousApp: NSRunningApplication?
    private var localKeyMonitor: Any?
    private var globalMouseMonitor: Any?

    public var isVisible: Bool {
        panel?.isVisible == true
    }

    public init(
        store: ClipboardStore,
        settings: AppSettings,
        monitor: PasteboardMonitor,
        pasteService: PasteService,
        recents: RecentPickerStore,
        eventTapManager: EventTapManager,
        updateService: UpdateService,
        launchAtLoginService: LaunchAtLoginService,
        onSnipArea: @escaping () -> Void,
        onShortcutsChanged: @escaping () -> Void,
        onRecheckAccessibility: @escaping () -> Void
    ) {
        self.store = store
        self.settings = settings
        self.monitor = monitor
        self.pasteService = pasteService
        self.recents = recents
        self.eventTapManager = eventTapManager
        self.updateService = updateService
        self.launchAtLoginService = launchAtLoginService
        self.viewModel = PanelViewModel()
        self.onSnipArea = onSnipArea
        self.onShortcutsChanged = onShortcutsChanged
        self.onRecheckAccessibility = onRecheckAccessibility
    }

    public func toggle() {
        if isVisible {
            hide()
        } else {
            show()
        }
    }

    public func show(openSettings: Bool = false) {
        let currentFrontmost = NSWorkspace.shared.frontmostApplication
        if currentFrontmost?.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp = currentFrontmost
        }

        viewModel.refreshAccessibilityStatus()
        launchAtLoginService.refresh()
        onRecheckAccessibility()
        viewModel.showSettings = openSettings
        viewModel.selectedIndex = 0
        if !openSettings {
            viewModel.searchQuery = ""
        }

        let panel = ensurePanel()
        let origin = computePanelOrigin()
        panel.setFrameOrigin(origin)
        panel.orderFrontRegardless()
        panel.makeKey()

        installEventMonitors()
    }

    public func hide() {
        removeEventMonitors()
        panel?.orderOut(nil)
    }

    public func pasteItem(_ item: ClipboardItem, plainTextOnly: Bool) {
        let newCount = pasteService.writeToPasteboard(
            item: item,
            store: store,
            plainTextOnly: plainTextOnly
        )
        monitor.ignoreNextChange(expectedChangeCount: newCount)
        let messageKey = plainTextOnly ? "toast.copied_plain" : "toast.copied"
        finishPasteFlow(copiedFallbackMessage: L10n.string(messageKey, language: settings.language))
    }

    public func pastePickerText(_ text: String) {
        recents.record(text)
        let newCount = pasteService.writeTextToPasteboard(text)
        monitor.ignoreNextChange(expectedChangeCount: newCount)
        finishPasteFlow(copiedFallbackMessage: L10n.format("toast.copied_value_format", language: settings.language, text))
    }

    private func finishPasteFlow(copiedFallbackMessage: String) {
        let shouldAutoPaste = settings.autoPasteEnabled && PasteService.isAccessibilityTrusted()
        let targetApp = previousApp

        if shouldAutoPaste {
            hide()
            if let targetApp, targetApp.bundleIdentifier != Bundle.main.bundleIdentifier {
                targetApp.activate(options: [])
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
                self?.pasteService.triggerSystemPaste()
            }
        } else {
            viewModel.refreshAccessibilityStatus()
            viewModel.showToast(copiedFallbackMessage)
            hide()
            if let targetApp, targetApp.bundleIdentifier != Bundle.main.bundleIdentifier {
                targetApp.activate(options: [])
            }
        }
    }

    private func ensurePanel() -> FloatingPanel {
        if let existing = panel {
            return existing
        }

        let rect = NSRect(origin: .zero, size: Self.panelSize)
        let created = FloatingPanel(
            contentRect: rect,
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        created.isFloatingPanel = true
        created.level = .floating
        created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        created.isOpaque = false
        created.backgroundColor = .clear
        created.hasShadow = true
        created.hidesOnDeactivate = false
        created.isMovableByWindowBackground = true

        let visualEffect = NSVisualEffectView(frame: rect)
        visualEffect.material = .popover
        visualEffect.blendingMode = .behindWindow
        visualEffect.state = .active
        visualEffect.wantsLayer = true
        visualEffect.layer?.cornerRadius = 12
        visualEffect.layer?.masksToBounds = true
        visualEffect.autoresizingMask = [.width, .height]

        let rootView = MainPanelView(
            store: store,
            settings: settings,
            recents: recents,
            eventTapManager: eventTapManager,
            updateService: updateService,
            launchAtLoginService: launchAtLoginService,
            viewModel: viewModel,
            onPasteItem: { [weak self] item, plainTextOnly in
                self?.pasteItem(item, plainTextOnly: plainTextOnly)
            },
            onPastePickerText: { [weak self] text in
                self?.pastePickerText(text)
            },
            onSnipArea: onSnipArea,
            onClose: { [weak self] in
                self?.hide()
            },
            onShortcutsChanged: onShortcutsChanged,
            onRecheckAccessibility: onRecheckAccessibility
        )

        let hosting = NSHostingView(rootView: rootView)
        hosting.frame = visualEffect.bounds
        hosting.autoresizingMask = [.width, .height]
        visualEffect.addSubview(hosting)

        created.contentView = visualEffect
        self.panel = created
        return created
    }

    private func installEventMonitors() {
        removeEventMonitors()

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isVisible else { return event }
            return self.handleLocalKeyDown(event) ? nil : event
        }

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let panel = self.panel, panel.isVisible else { return }
                let mouseLocation = NSEvent.mouseLocation
                if !panel.frame.contains(mouseLocation) {
                    self.hide()
                }
            }
        }
    }

    private func removeEventMonitors() {
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
    }

    private func handleLocalKeyDown(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        if event.keyCode == UInt16(kVK_Escape) {
            if viewModel.showSettings {
                viewModel.showSettings = false
            } else if !viewModel.searchQuery.isEmpty {
                viewModel.searchQuery = ""
            } else {
                hide()
            }
            return true
        }

        guard viewModel.activeTab == .clipboard && !viewModel.showSettings else {
            return false
        }

        let visibleItems = store.filteredItems(query: viewModel.searchQuery)
        guard !visibleItems.isEmpty else { return false }

        switch event.keyCode {
        case UInt16(kVK_DownArrow):
            viewModel.selectedIndex = min(viewModel.selectedIndex + 1, visibleItems.count - 1)
            return true

        case UInt16(kVK_UpArrow):
            viewModel.selectedIndex = max(viewModel.selectedIndex - 1, 0)
            return true

        case UInt16(kVK_Return), UInt16(kVK_ANSI_KeypadEnter):
            let clamped = min(max(0, viewModel.selectedIndex), visibleItems.count - 1)
            let item = visibleItems[clamped]
            pasteItem(item, plainTextOnly: flags.contains(.shift))
            return true

        case UInt16(kVK_ANSI_P) where flags.contains(.command):
            let clamped = min(max(0, viewModel.selectedIndex), visibleItems.count - 1)
            store.togglePin(id: visibleItems[clamped].id)
            return true

        case UInt16(kVK_Delete) where flags.contains(.command):
            let clamped = min(max(0, viewModel.selectedIndex), visibleItems.count - 1)
            store.delete(id: visibleItems[clamped].id)
            let newCount = store.filteredItems(query: viewModel.searchQuery).count
            if viewModel.selectedIndex >= newCount {
                viewModel.selectedIndex = max(0, newCount - 1)
            }
            return true

        default:
            if flags.contains(.command), let quickIndex = quickNumberIndex(for: event.keyCode) {
                if quickIndex < visibleItems.count {
                    pasteItem(visibleItems[quickIndex], plainTextOnly: flags.contains(.shift))
                    return true
                }
            }
            return false
        }
    }

    private func quickNumberIndex(for keyCode: UInt16) -> Int? {
        switch Int(keyCode) {
        case kVK_ANSI_1: return 0
        case kVK_ANSI_2: return 1
        case kVK_ANSI_3: return 2
        case kVK_ANSI_4: return 3
        case kVK_ANSI_5: return 4
        case kVK_ANSI_6: return 5
        case kVK_ANSI_7: return 6
        case kVK_ANSI_8: return 7
        case kVK_ANSI_9: return 8
        default: return nil
        }
    }

    private func computePanelOrigin() -> NSPoint {
        let size = Self.panelSize
        let anchor = caretScreenPoint() ?? NSEvent.mouseLocation
        let targetScreen = NSScreen.screens.first(where: { $0.frame.contains(anchor) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let screen = targetScreen else {
            return NSPoint(x: anchor.x, y: anchor.y - size.height)
        }

        let visible = screen.visibleFrame
        let rawOrigin = NSPoint(
            x: anchor.x - 24,
            y: anchor.y - size.height - 10
        )

        let clampedX = min(max(rawOrigin.x, visible.minX + 8), visible.maxX - size.width - 8)
        let clampedY = min(max(rawOrigin.y, visible.minY + 8), visible.maxY - size.height - 8)
        return NSPoint(x: clampedX, y: clampedY)
    }

    private func caretScreenPoint() -> NSPoint? {
        guard PasteService.isAccessibilityTrusted() else { return nil }

        let systemWide = AXUIElementCreateSystemWide()
        var focusedRef: CFTypeRef?
        let focusStatus = AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedUIElementAttribute as CFString,
            &focusedRef
        )
        guard focusStatus == .success, let focusedElement = focusedRef else {
            return nil
        }
        let axElement = focusedElement as! AXUIElement

        var rangeRef: CFTypeRef?
        let rangeStatus = AXUIElementCopyAttributeValue(
            axElement,
            kAXSelectedTextRangeAttribute as CFString,
            &rangeRef
        )
        guard rangeStatus == .success, let rangeValue = rangeRef else {
            return nil
        }

        var boundsRef: CFTypeRef?
        let boundsStatus = AXUIElementCopyParameterizedAttributeValue(
            axElement,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            rangeValue,
            &boundsRef
        )
        guard boundsStatus == .success,
              let boundsValue = boundsRef,
              CFGetTypeID(boundsValue) == AXValueGetTypeID() else {
            return nil
        }

        var axRect = CGRect.zero
        guard AXValueGetValue(boundsValue as! AXValue, .cgRect, &axRect),
              !axRect.isEmpty || axRect.origin != .zero else {
            return nil
        }

        guard let primaryHeight = NSScreen.screens.first?.frame.height else {
            return nil
        }

        let appKitBottomY = primaryHeight - axRect.origin.y - axRect.size.height
        return NSPoint(x: axRect.origin.x, y: appKitBottomY)
    }
}
