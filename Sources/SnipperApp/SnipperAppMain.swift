import AppKit
import Combine
import SnipperCore

@main
@MainActor
final class SnipperAppDelegate: NSObject, NSApplicationDelegate {
    private var settings: AppSettings!
    private var store: ClipboardStore!
    private var monitor: PasteboardMonitor!
    private var pasteService: PasteService!
    private var screenshotService: ScreenshotService!
    private var recents: RecentPickerStore!
    private var hotkeyManager: GlobalHotkeyManager!
    private var screenshotInterceptor: ScreenshotShortcutInterceptor!
    private var updateService: UpdateService!
    private var panelController: FloatingPanelController!

    private var statusItem: NSStatusItem!
    private var openPanelMenuItem: NSMenuItem!
    private var snipAreaMenuItem: NSMenuItem!
    private var toggleRecordingMenuItem: NSMenuItem!
    private var toggleCmdShift4MenuItem: NSMenuItem!
    private var clearUnpinnedMenuItem: NSMenuItem!
    private var checkUpdatesMenuItem: NSMenuItem!
    private var settingsMenuItem: NSMenuItem!
    private var quitMenuItem: NSMenuItem!
    private var cancellables = Set<AnyCancellable>()

    static func main() {
        let app = NSApplication.shared
        let delegate = SnipperAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        settings = AppSettings()
        store = ClipboardStore(settings: settings)
        store.load()

        pasteService = PasteService()
        screenshotService = ScreenshotService()
        monitor = PasteboardMonitor(store: store, settings: settings)
        recents = RecentPickerStore()
        hotkeyManager = GlobalHotkeyManager()
        screenshotInterceptor = ScreenshotShortcutInterceptor()
        updateService = UpdateService()

        panelController = FloatingPanelController(
            store: store,
            settings: settings,
            monitor: monitor,
            pasteService: pasteService,
            recents: recents,
            screenshotInterceptor: screenshotInterceptor,
            updateService: updateService,
            onSnipArea: { [weak self] in
                self?.triggerSnip()
            },
            onShortcutsChanged: { [weak self] in
                self?.registerGlobalHotkeys()
                self?.syncScreenshotInterceptor()
            },
            onRecheckAccessibility: { [weak self] in
                self?.syncScreenshotInterceptor()
            }
        )

        setupStatusItem()
        observeSettings()
        registerGlobalHotkeys()
        syncScreenshotInterceptor()
        monitor.start()

        if settings.checkUpdatesOnLaunch {
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                await self?.updateService.checkForUpdates(silent: true)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor?.stop()
        hotkeyManager?.unregisterAll()
        screenshotInterceptor?.stop()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "list.clipboard", accessibilityDescription: "Snipper")
            image?.isTemplate = true
            button.image = image
        }

        let menu = NSMenu()

        openPanelMenuItem = NSMenuItem(
            title: "",
            action: #selector(handleOpenPanel),
            keyEquivalent: ""
        )
        openPanelMenuItem.target = self
        menu.addItem(openPanelMenuItem)

        snipAreaMenuItem = NSMenuItem(
            title: "",
            action: #selector(handleSnipArea),
            keyEquivalent: ""
        )
        snipAreaMenuItem.target = self
        menu.addItem(snipAreaMenuItem)

        menu.addItem(.separator())

        toggleRecordingMenuItem = NSMenuItem(
            title: "",
            action: #selector(handleToggleRecording),
            keyEquivalent: ""
        )
        toggleRecordingMenuItem.target = self
        menu.addItem(toggleRecordingMenuItem)

        toggleCmdShift4MenuItem = NSMenuItem(
            title: "",
            action: #selector(handleToggleCmdShift4),
            keyEquivalent: ""
        )
        toggleCmdShift4MenuItem.target = self
        menu.addItem(toggleCmdShift4MenuItem)

        clearUnpinnedMenuItem = NSMenuItem(
            title: "",
            action: #selector(handleClearUnpinned),
            keyEquivalent: ""
        )
        clearUnpinnedMenuItem.target = self
        menu.addItem(clearUnpinnedMenuItem)

        checkUpdatesMenuItem = NSMenuItem(
            title: "",
            action: #selector(handleCheckUpdates),
            keyEquivalent: ""
        )
        checkUpdatesMenuItem.target = self
        menu.addItem(checkUpdatesMenuItem)

        settingsMenuItem = NSMenuItem(
            title: "",
            action: #selector(handleOpenSettings),
            keyEquivalent: ","
        )
        settingsMenuItem.target = self
        menu.addItem(settingsMenuItem)

        menu.addItem(.separator())

        quitMenuItem = NSMenuItem(
            title: "",
            action: #selector(handleQuit),
            keyEquivalent: "q"
        )
        quitMenuItem.target = self
        menu.addItem(quitMenuItem)

        statusItem.menu = menu
        refreshMenuTitles()
    }

    private func refreshMenuTitles() {
        let lang = settings.language
        statusItem?.button?.toolTip = "Snipper (\(settings.hotkeyPreset.displayTitle))"

        openPanelMenuItem?.title = L10n.format("menu.open_format", language: lang, settings.hotkeyPreset.displayTitle)

        let snipShortcutHint: String
        if settings.interceptCmdShift4 && screenshotInterceptor.isActive {
            snipShortcutHint = "⌘⇧4"
        } else if settings.snipHotkeyPreset != .disabled {
            snipShortcutHint = settings.snipHotkeyPreset.displayTitle(language: lang)
        } else {
            snipShortcutHint = "⌘⇧4"
        }
        snipAreaMenuItem?.title = L10n.format("menu.snip_format", language: lang, snipShortcutHint)

        toggleRecordingMenuItem?.title = L10n.string("menu.history_active", language: lang)
        toggleRecordingMenuItem?.state = settings.isRecordingPaused ? .off : .on

        toggleCmdShift4MenuItem?.title = L10n.string("menu.capture_cmd_shift_4", language: lang)
        toggleCmdShift4MenuItem?.state = settings.interceptCmdShift4 ? .on : .off

        clearUnpinnedMenuItem?.title = L10n.string("menu.clear_unpinned", language: lang)
        if let release = updateService.availableRelease {
            checkUpdatesMenuItem?.title = L10n.format("menu.update_available_format", language: lang, release.version)
        } else {
            checkUpdatesMenuItem?.title = L10n.string("menu.check_updates", language: lang)
        }
        settingsMenuItem?.title = L10n.string("menu.settings", language: lang)
        quitMenuItem?.title = L10n.string("menu.quit", language: lang)
    }

    private func observeSettings() {
        settings.$isRecordingPaused
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshMenuTitles()
            }
            .store(in: &cancellables)

        settings.$hotkeyPreset
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshMenuTitles()
            }
            .store(in: &cancellables)

        settings.$snipHotkeyPreset
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshMenuTitles()
            }
            .store(in: &cancellables)

        settings.$interceptCmdShift4
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.syncScreenshotInterceptor()
                self?.refreshMenuTitles()
            }
            .store(in: &cancellables)

        settings.$language
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshMenuTitles()
            }
            .store(in: &cancellables)

        updateService.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshMenuTitles()
            }
            .store(in: &cancellables)

        settings.$maxUnpinnedItems
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.store.trimToHistoryLimit()
            }
            .store(in: &cancellables)
    }

    private func registerGlobalHotkeys() {
        let panelPreset = settings.hotkeyPreset
        hotkeyManager.register(
            action: .togglePanel,
            keyCode: panelPreset.keyCode,
            modifiers: panelPreset.carbonModifiers
        ) { [weak self] in
            self?.panelController.toggle()
        }

        let snipPreset = settings.snipHotkeyPreset
        if let keyCode = snipPreset.keyCode, let modifiers = snipPreset.carbonModifiers {
            hotkeyManager.register(
                action: .snipArea,
                keyCode: keyCode,
                modifiers: modifiers
            ) { [weak self] in
                self?.triggerSnip()
            }
        } else {
            hotkeyManager.unregister(action: .snipArea)
        }
    }

    private func syncScreenshotInterceptor() {
        if settings.interceptCmdShift4 {
            _ = screenshotInterceptor.start { [weak self] in
                self?.triggerSnip()
            }
        } else {
            screenshotInterceptor.stop()
        }
        refreshMenuTitles()
    }

    private func triggerSnip() {
        let wasVisible = panelController.isVisible
        if wasVisible {
            panelController.hide()
        }

        let delay: TimeInterval = wasVisible ? 0.12 : 0.02
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            self.screenshotService.captureSelectionToClipboard { [weak self] in
                self?.monitor.checkForChanges()
            }
        }
    }

    @objc private func handleOpenPanel() {
        panelController.show(openSettings: false)
    }

    @objc private func handleSnipArea() {
        triggerSnip()
    }

    @objc private func handleOpenSettings() {
        panelController.show(openSettings: true)
    }

    @objc private func handleCheckUpdates() {
        panelController.show(openSettings: true)
        Task { [weak self] in
            await self?.updateService.checkForUpdates(silent: false)
        }
    }

    @objc private func handleToggleRecording() {
        settings.isRecordingPaused.toggle()
    }

    @objc private func handleToggleCmdShift4() {
        settings.interceptCmdShift4.toggle()
    }

    @objc private func handleClearUnpinned() {
        store.clearUnpinned()
    }

    @objc private func handleQuit() {
        NSApp.terminate(nil)
    }
}
