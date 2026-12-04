import ApplicationServices
import Carbon.HIToolbox
import Combine
import Foundation

@MainActor
public final class EventTapManager: ObservableObject {
    @Published public private(set) var isActive: Bool = false

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    private nonisolated(unsafe) var interceptCmdShift4Enabled: Bool = false
    private nonisolated(unsafe) var interceptFnTapEnabled: Bool = false
    private nonisolated(unsafe) var fnTapDetector = FnTapDetector()
    private let stateLock = NSLock()

    private var onCmdShift4: (@MainActor () -> Void)?
    private var onFnTap: (@MainActor () -> Void)?

    public init() {}

    deinit {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
    }

    public nonisolated static func isCmdShift4(keyCode: Int64, flags: CGEventFlags) -> Bool {
        guard keyCode == Int64(kVK_ANSI_4) else { return false }
        let relevant: CGEventFlags = [.maskCommand, .maskShift, .maskControl, .maskAlternate]
        return flags.intersection(relevant) == [.maskCommand, .maskShift]
    }

    @discardableResult
    public func configure(
        interceptCmdShift4: Bool,
        interceptFnTap: Bool,
        onCmdShift4: @escaping @MainActor () -> Void,
        onFnTap: @escaping @MainActor () -> Void
    ) -> Bool {
        stateLock.lock()
        self.interceptCmdShift4Enabled = interceptCmdShift4
        self.interceptFnTapEnabled = interceptFnTap
        self.fnTapDetector.reset()
        stateLock.unlock()

        self.onCmdShift4 = onCmdShift4
        self.onFnTap = onFnTap

        guard interceptCmdShift4 || interceptFnTap else {
            stop()
            return false
        }

        if eventTap != nil {
            isActive = true
            return true
        }

        return startTap()
    }

    public func stop() {
        stateLock.lock()
        interceptCmdShift4Enabled = false
        interceptFnTapEnabled = false
        fnTapDetector.reset()
        stateLock.unlock()

        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            self.eventTap = nil
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            self.runLoopSource = nil
        }
        onCmdShift4 = nil
        onFnTap = nil
        isActive = false
    }

    private func startTap() -> Bool {
        let mask = CGEventMask(
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue)
        )
        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo -> Unmanaged<CGEvent>? in
                guard let userInfo else {
                    return Unmanaged.passUnretained(event)
                }

                let manager = Unmanaged<EventTapManager>.fromOpaque(userInfo).takeUnretainedValue()
                return manager.handleEvent(type: type, event: event)
            },
            userInfo: userInfo
        ) else {
            isActive = false
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap = tap
        self.runLoopSource = source
        self.isActive = true
        return true
    }

    private nonisolated func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            reenableTapFromCallback()
            return Unmanaged.passUnretained(event)
        }

        switch type {
        case .keyDown:
            stateLock.lock()
            let cmdShift4On = interceptCmdShift4Enabled
            fnTapDetector.handleInterruptingEvent()
            stateLock.unlock()

            if cmdShift4On {
                let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
                if Self.isCmdShift4(keyCode: keyCode, flags: event.flags) {
                    dispatchCmdShift4()
                    return nil
                }
            }

        case .leftMouseDown, .rightMouseDown:
            stateLock.lock()
            fnTapDetector.handleInterruptingEvent()
            stateLock.unlock()

        case .flagsChanged:
            stateLock.lock()
            let fnOn = interceptFnTapEnabled
            let triggered = fnOn ? fnTapDetector.handleFlagsChanged(
                flags: event.flags,
                timestamp: ProcessInfo.processInfo.systemUptime
            ) : false
            stateLock.unlock()

            if triggered {
                dispatchFnTap()
            }

        default:
            break
        }

        return Unmanaged.passUnretained(event)
    }

    private nonisolated func reenableTapFromCallback() {
        Task { @MainActor [weak self] in
            guard let self, let tap = self.eventTap else { return }
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    private nonisolated func dispatchCmdShift4() {
        Task { @MainActor [weak self] in
            self?.onCmdShift4?()
        }
    }

    private nonisolated func dispatchFnTap() {
        Task { @MainActor [weak self] in
            self?.onFnTap?()
        }
    }
}
