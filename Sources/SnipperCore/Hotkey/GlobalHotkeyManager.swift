import Carbon.HIToolbox
import Foundation

public enum HotkeyAction: UInt32, CaseIterable, Sendable {
    case togglePanel = 1
    case snipArea = 2
}

public final class GlobalHotkeyManager {
    private static let hotKeySignature: OSType = 0x534E5052 // 'SNPR'

    private var eventHandlerRef: EventHandlerRef?
    private var registeredHotKeys: [UInt32: EventHotKeyRef] = [:]
    private var handlers: [UInt32: @MainActor () -> Void] = [:]

    public init() {}

    deinit {
        unregisterAll()
    }

    public func register(
        action: HotkeyAction,
        keyCode: UInt32,
        modifiers: UInt32,
        onTrigger: @escaping @MainActor () -> Void
    ) {
        unregister(action: action)
        ensureEventHandlerInstalled()

        let id = action.rawValue
        handlers[id] = onTrigger

        let hotKeyID = EventHotKeyID(
            signature: Self.hotKeySignature,
            id: id
        )

        var hotKeyRef: EventHotKeyRef?
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        if status == noErr, let hotKeyRef {
            registeredHotKeys[id] = hotKeyRef
        } else {
            handlers.removeValue(forKey: id)
        }
    }

    public func unregister(action: HotkeyAction) {
        let id = action.rawValue
        if let hotKeyRef = registeredHotKeys.removeValue(forKey: id) {
            UnregisterEventHotKey(hotKeyRef)
        }
        handlers.removeValue(forKey: id)
    }

    public func unregisterAll() {
        for hotKeyRef in registeredHotKeys.values {
            UnregisterEventHotKey(hotKeyRef)
        }
        registeredHotKeys.removeAll()
        handlers.removeAll()

        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    private func ensureEventHandlerInstalled() {
        guard eventHandlerRef == nil else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, eventRef, userData -> OSStatus in
                guard let eventRef, let userData else {
                    return OSStatus(eventNotHandledErr)
                }

                var hotKeyID = EventHotKeyID()
                let paramStatus = GetEventParameter(
                    eventRef,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )

                guard paramStatus == noErr,
                      hotKeyID.signature == GlobalHotkeyManager.hotKeySignature else {
                    return OSStatus(eventNotHandledErr)
                }

                let manager = Unmanaged<GlobalHotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                manager.handleHotKeyPressed(id: hotKeyID.id)
                return noErr
            },
            1,
            &eventType,
            userData,
            &eventHandlerRef
        )
    }

    private func handleHotKeyPressed(id: UInt32) {
        guard let callback = handlers[id] else { return }
        Task { @MainActor in
            callback()
        }
    }
}
