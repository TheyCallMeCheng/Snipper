import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation

@MainActor
public final class PasteService {
    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public static func isAccessibilityTrusted(prompt: Bool = false) -> Bool {
        if prompt {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            let options = [key: true] as CFDictionary
            return AXIsProcessTrustedWithOptions(options)
        }
        return AXIsProcessTrusted()
    }

    public static func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    @discardableResult
    public func writeToPasteboard(
        item: ClipboardItem,
        store: ClipboardStore,
        plainTextOnly: Bool
    ) -> Int {
        pasteboard.clearContents()

        switch item.kind {
        case .text:
            let text = item.plainText ?? ""
            pasteboard.setString(text, forType: .string)

        case .richText:
            let text = item.plainText ?? ""
            if plainTextOnly {
                pasteboard.setString(text, forType: .string)
            } else {
                var types: [NSPasteboard.PasteboardType] = [.string]
                if item.rtfData != nil { types.append(.rtf) }
                if item.htmlString != nil { types.append(.html) }
                pasteboard.declareTypes(types, owner: nil)
                pasteboard.setString(text, forType: .string)
                if let rtfData = item.rtfData {
                    pasteboard.setData(rtfData, forType: .rtf)
                }
                if let htmlData = item.htmlString?.data(using: .utf8) {
                    pasteboard.setData(htmlData, forType: .html)
                }
            }

        case .image:
            if let pngData = store.loadImageData(for: item) {
                var types: [NSPasteboard.PasteboardType] = [.png]
                var tiffData: Data?
                if let image = NSImage(data: pngData), let converted = image.tiffRepresentation {
                    tiffData = converted
                    types.append(.tiff)
                }
                pasteboard.declareTypes(types, owner: nil)
                pasteboard.setData(pngData, forType: .png)
                if let tiffData {
                    pasteboard.setData(tiffData, forType: .tiff)
                }
            }

        case .fileURL:
            let paths = item.filePaths ?? []
            if plainTextOnly {
                pasteboard.setString(paths.joined(separator: "\n"), forType: .string)
            } else {
                let urls = paths.map { NSURL(fileURLWithPath: $0) }
                pasteboard.writeObjects(urls)
            }
        }

        return pasteboard.changeCount
    }

    @discardableResult
    public func writeTextToPasteboard(_ text: String) -> Int {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        return pasteboard.changeCount
    }

    public func triggerSystemPaste() {
        guard let source = CGEventSource(stateID: .combinedSessionState) else { return }
        let keyCode = CGKeyCode(kVK_ANSI_V)
        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) else {
            return
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}
