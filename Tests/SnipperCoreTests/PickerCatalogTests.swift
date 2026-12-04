import Foundation
import SnipperCore

@MainActor
enum PickerCatalogTests {
    static let allTests: [(name: String, run: @MainActor () throws -> Void)] = [
        ("PickerCatalogTests.catalogsPopulatedAndSearchable", catalogsPopulatedAndSearchable),
        ("PickerCatalogTests.recentPickerStoreDeduplicatesAndCaps", recentPickerStoreDeduplicatesAndCaps)
    ]

    static func catalogsPopulatedAndSearchable() throws {
        try expect(!PickerCatalog.emojiCategories.isEmpty, "Emoji categories should not be empty")
        try expect(!PickerCatalog.kaomojiCategories.isEmpty, "Kaomoji categories should not be empty")
        try expect(!PickerCatalog.symbolCategories.isEmpty, "Symbol categories should not be empty")

        try expect(PickerCatalog.searchEmojis(query: "heart").contains { $0.symbol == "❤️" }, "Should find heart emoji in English")
        try expect(PickerCatalog.searchEmojis(query: "cuore").contains { $0.symbol == "❤️" }, "Should find heart emoji in Italian")
        try expect(PickerCatalog.searchKaomoji(query: "shrug").contains { $0.text.contains("ツ") }, "Should find shrug kaomoji")
        try expect(PickerCatalog.searchSymbols(query: "euro").contains { $0.symbol == "€" }, "Should find Euro symbol")
        try expect(PickerCatalog.searchSymbols(query: "command").contains { $0.symbol == "⌘" }, "Should find Command symbol")
    }

    static func recentPickerStoreDeduplicatesAndCaps() throws {
        let suiteName = "PickerCatalogTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
        }

        let store = RecentPickerStore(defaults: defaults, key: "test.recents")

        for i in 1...20 {
            store.record("item-\(i)")
        }
        try expect(store.recents.count == RecentPickerStore.maxCount, "Recents should be capped at \(RecentPickerStore.maxCount)")
        try expect(store.recents.first == "item-20", "Most recent item should be first")

        store.record("item-10")
        try expect(store.recents.count == RecentPickerStore.maxCount, "Count should stay capped")
        try expect(store.recents.first == "item-10", "Re-recorded item should move to top")
        try expect(store.recents.filter { $0 == "item-10" }.count == 1, "Re-recorded item should be deduplicated")
    }
}
