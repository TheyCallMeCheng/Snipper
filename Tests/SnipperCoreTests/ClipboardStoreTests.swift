import AppKit
import Foundation
import SnipperCore

@MainActor
enum ClipboardStoreTests {
    static let allTests: [(name: String, run: @MainActor () throws -> Void)] = [
        ("ClipboardStoreTests.addingTextOrdersNewestFirst", addingTextOrdersNewestFirst),
        ("ClipboardStoreTests.deduplicationPreservesPinnedState", deduplicationPreservesPinnedState),
        ("ClipboardStoreTests.clearUnpinnedPreservesPinnedAndDeletesImages", clearUnpinnedPreservesPinnedAndDeletesImages),
        ("ClipboardStoreTests.evictionLimitEvictsOldestUnpinnedOnly", evictionLimitEvictsOldestUnpinnedOnly),
        ("ClipboardStoreTests.persistenceRoundTripAndRestartPolicy", persistenceRoundTripAndRestartPolicy),
        ("ClipboardStoreTests.filteredItemsMatchesAllKinds", filteredItemsMatchesAllKinds),
        ("ClipboardStoreTests.concealedAndTransientTypesIgnored", concealedAndTransientTypesIgnored)
    ]

    private static func withTempEnv(_ body: (ClipboardStore, AppSettings, URL) throws -> Void) throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SnipperCoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let suiteName = "SnipperCoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempDir)
        }

        let settings = AppSettings(defaults: defaults)
        let store = ClipboardStore(storageDirectory: tempDir, settings: settings)
        store.load()
        try body(store, settings, tempDir)
    }

    static func addingTextOrdersNewestFirst() throws {
        try withTempEnv { store, _, _ in
            store.addText("First")
            store.addText("Second")
            store.addText("Third")

            try expect(store.items.map(\.plainText) == ["Third", "Second", "First"], "Items should be ordered newest first")
        }
    }

    static func deduplicationPreservesPinnedState() throws {
        try withTempEnv { store, _, _ in
            store.addText("Alpha")
            store.addText("Beta")
            let alphaID = try require(store.items.last?.id)
            store.togglePin(id: alphaID)

            store.addText("Alpha")

            try expect(store.items.count == 2, "Duplicate should not create extra entry")
            try expect(store.items.first?.plainText == "Alpha", "Duplicate should move to top")
            try expect(store.items.first?.isPinned == true, "Pinned state should be preserved")
        }
    }

    static func clearUnpinnedPreservesPinnedAndDeletesImages() throws {
        try withTempEnv { store, _, _ in
            let pngA = makeSamplePNGData(color: .systemBlue)
            let pngB = makeSamplePNGData(color: .systemRed)

            store.addImage(pngData: pngA, width: 16, height: 16)
            let pinnedID = try require(store.items.first?.id)
            let pinnedImageURL = try require(store.imageURL(for: store.items.first!))
            store.togglePin(id: pinnedID)

            store.addImage(pngData: pngB, width: 16, height: 16)
            let unpinnedImageURL = try require(store.imageURL(for: store.items.first!))
            store.addText("Temporary text")

            try expect(FileManager.default.fileExists(atPath: pinnedImageURL.path), "Pinned image should exist before clear")
            try expect(FileManager.default.fileExists(atPath: unpinnedImageURL.path), "Unpinned image should exist before clear")

            store.clearUnpinned()

            try expect(store.items.count == 1, "Only pinned item should remain")
            try expect(store.items.first?.id == pinnedID, "Remaining item should be the pinned one")
            try expect(FileManager.default.fileExists(atPath: pinnedImageURL.path), "Pinned image file must remain")
            try expect(!FileManager.default.fileExists(atPath: unpinnedImageURL.path), "Unpinned image file must be deleted")
        }
    }

    static func evictionLimitEvictsOldestUnpinnedOnly() throws {
        try withTempEnv { store, settings, _ in
            settings.maxUnpinnedItems = 3

            store.addText("Pinned-1")
            let pinnedID = try require(store.items.first?.id)
            store.togglePin(id: pinnedID)

            store.addText("U1")
            store.addText("U2")
            store.addText("U3")
            store.addText("U4")

            let texts = store.items.compactMap(\.plainText)
            try expect(texts.contains("Pinned-1"), "Pinned item must never be evicted")
            try expect(texts.filter { $0 != "Pinned-1" } == ["U4", "U3", "U2"], "Oldest unpinned item U1 should be evicted")
        }
    }

    static func persistenceRoundTripAndRestartPolicy() throws {
        try withTempEnv { store1, settings, tempDir in
            settings.persistUnpinnedOnRestart = true
            store1.addText("Pinned item")
            let pinnedID = try require(store1.items.first?.id)
            store1.togglePin(id: pinnedID)
            store1.addText("Unpinned item")

            let store2 = ClipboardStore(storageDirectory: tempDir, settings: settings)
            store2.load()
            try expect(
                store2.items.map(\.plainText) == ["Unpinned item", "Pinned item"],
                "Both items should persist when persistUnpinnedOnRestart is true"
            )

            settings.persistUnpinnedOnRestart = false
            let store3 = ClipboardStore(storageDirectory: tempDir, settings: settings)
            store3.load()
            try expect(
                store3.items.map(\.plainText) == ["Pinned item"],
                "Only pinned items should remain when persistUnpinnedOnRestart is false"
            )
        }
    }

    static func filteredItemsMatchesAllKinds() throws {
        try withTempEnv { store, _, _ in
            store.addText("Groceries: bread and milk")
            store.addText("Formatted note", rtfData: Data("rtf".utf8), htmlString: nil)
            store.addFileURLs([URL(fileURLWithPath: "/Users/test/Desktop/Invoice2026.pdf")])

            try expect(store.filteredItems(query: "milk").count == 1, "Should match plain text")
            try expect(store.filteredItems(query: "invoice").count == 1, "Should match file path")
            try expect(store.filteredItems(query: "rtf").count == 1, "Should match RTF badge")
            try expect(store.filteredItems(query: "   ").count == 3, "Whitespace query should return all items")
        }
    }

    static func concealedAndTransientTypesIgnored() throws {
        let concealed = [
            NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"),
            .string
        ]
        let transient = [
            NSPasteboard.PasteboardType("org.nspasteboard.TransientType"),
            .string
        ]
        let onePassword = [
            NSPasteboard.PasteboardType("com.agilebits.onepassword"),
            .string
        ]
        let normal = [NSPasteboard.PasteboardType.string]

        try expect(PasteboardMonitor.isConcealedOrTransient(types: concealed), "ConcealedType must be ignored")
        try expect(PasteboardMonitor.isConcealedOrTransient(types: transient), "TransientType must be ignored")
        try expect(PasteboardMonitor.isConcealedOrTransient(types: onePassword), "1Password type must be ignored")
        try expect(!PasteboardMonitor.isConcealedOrTransient(types: normal), "Normal string must not be ignored")
    }

    private static func makeSamplePNGData(color: NSColor) -> Data {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 16,
            pixelsHigh: 16,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        color.setFill()
        NSRect(x: 0, y: 0, width: 16, height: 16).fill()
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])!
    }
}
