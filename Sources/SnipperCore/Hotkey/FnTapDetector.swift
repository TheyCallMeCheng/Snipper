import ApplicationServices
import Foundation

public struct FnTapDetector: Sendable {
    public let maxTapDuration: TimeInterval

    private var fnDownTimestamp: TimeInterval?
    private var wasInterrupted: Bool = false

    public init(maxTapDuration: TimeInterval = 0.45) {
        self.maxTapDuration = maxTapDuration
    }

    public mutating func handleFlagsChanged(flags: CGEventFlags, timestamp: TimeInterval) -> Bool {
        let otherMods: CGEventFlags = [.maskCommand, .maskShift, .maskControl, .maskAlternate]
        let hasOtherModifiers = !flags.intersection(otherMods).isEmpty

        if flags.contains(.maskSecondaryFn) {
            if hasOtherModifiers {
                wasInterrupted = true
            } else if fnDownTimestamp == nil {
                fnDownTimestamp = timestamp
                wasInterrupted = false
            }
            return false
        }

        let down = fnDownTimestamp
        let interrupted = wasInterrupted
        fnDownTimestamp = nil
        wasInterrupted = false

        guard let down, !interrupted, !hasOtherModifiers else {
            return false
        }
        return (timestamp - down) <= maxTapDuration
    }

    public mutating func handleInterruptingEvent() {
        if fnDownTimestamp != nil {
            wasInterrupted = true
        }
    }

    public mutating func reset() {
        fnDownTimestamp = nil
        wasInterrupted = false
    }
}
