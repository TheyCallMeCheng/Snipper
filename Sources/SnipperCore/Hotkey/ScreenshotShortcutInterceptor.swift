import ApplicationServices
import Carbon.HIToolbox
import Combine
import Foundation

@MainActor
public final class ScreenshotShortcutInterceptor: ObservableObject {
    @Published public private(set) var isActive: Bool = false

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var onTrigger: (@MainActor () -> Void)?

    public init() {}

    deinit {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
    }

    public static func isCmdShift4(keyCode: Int64, flags: CGEventFlags) -> Bool {
        guard keyCode == Int64(kVK_ANSI_4) else { return false }
        let relevant: CGEventFlags = [.maskCommand, .maskShift, .maskControl, .maskAlternate]
        return flags.intersection(relevant) == [.maskCommand, .maskShift]
    }

    @discardableResult
    public func start(onTrigger: @escaping @MainActor () -> Void) -> Bool {
        stop()
        self.onTrigger = onTrigger

        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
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

                let interceptor = Unmanaged<ScreenshotShortcutInterceptor>.fromOpaque(userInfo).takeUnretainedValue()

                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    interceptor.reenableTapFromCallback()
                    return Unmanaged.passUnretained(event)
                }

                guard type == .keyDown else {
                    return Unmanaged.passUnretained(event)
                }

                let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
                if ScreenshotShortcutInterceptor.isCmdShift4(keyCode: keyCode, flags: event.flags) {
                    interceptor.dispatchTrigger()
                    return nil
                }

                return Unmanaged.passUnretained(event)
            },
            userInfo: userInfo
        ) else {
            self.onTrigger = nil
            self.isActive = false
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

    public func stop() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            self.eventTap = nil
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            self.runLoopSource = nil
        }
        onTrigger = nil
        isActive = false
    }

    private nonisolated func reenableTapFromCallback() {
        Task { @MainActor [weak self] in
            guard let self, let tap = self.eventTap else { return }
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    private nonisolated func dispatchTrigger() {
        Task { @MainActor [weak self] in
            self?.onTrigger?()
        }
    }
}
