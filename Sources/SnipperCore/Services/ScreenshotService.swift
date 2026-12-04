import Foundation

@MainActor
public final class ScreenshotService {
    public private(set) var isCapturing: Bool = false

    public init() {}

    public func captureSelectionToClipboard(onComplete: (@MainActor () -> Void)? = nil) {
        runCapture(arguments: ["-i", "-c"], onComplete: onComplete)
    }

    public func captureFullScreenToClipboard(onComplete: (@MainActor () -> Void)? = nil) {
        runCapture(arguments: ["-c"], onComplete: onComplete)
    }

    private func runCapture(arguments: [String], onComplete: (@MainActor () -> Void)?) {
        guard !isCapturing else { return }
        isCapturing = true

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = arguments
        process.terminationHandler = { _ in
            Task { @MainActor [weak self] in
                self?.isCapturing = false
                onComplete?()
            }
        }

        do {
            try process.run()
        } catch {
            isCapturing = false
            onComplete?()
        }
    }
}
