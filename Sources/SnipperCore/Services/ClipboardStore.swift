import Combine
import Foundation

@MainActor
public final class ClipboardStore: ObservableObject {
    public static let maxImageByteCount = 10 * 1024 * 1024

    public let storageDirectory: URL
    public let imagesDirectory: URL
    private let historyFileURL: URL
    private let settings: AppSettings
    private let fileManager: FileManager

    @Published public private(set) var items: [ClipboardItem] = []

    public var hasUnpinnedItems: Bool {
        items.contains { !$0.isPinned }
    }

    public init(
        storageDirectory: URL? = nil,
        settings: AppSettings,
        fileManager: FileManager = .default
    ) {
        let baseDirectory: URL
        if let storageDirectory {
            baseDirectory = storageDirectory
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
            baseDirectory = appSupport.appendingPathComponent("Snipper", isDirectory: true)
        }

        self.storageDirectory = baseDirectory
        self.imagesDirectory = baseDirectory.appendingPathComponent("images", isDirectory: true)
        self.historyFileURL = baseDirectory.appendingPathComponent("history.json", isDirectory: false)
        self.settings = settings
        self.fileManager = fileManager
    }

    public func load() {
        ensureDirectoriesExist()

        guard fileManager.fileExists(atPath: historyFileURL.path),
              let data = try? Data(contentsOf: historyFileURL) else {
            items = []
            cleanupOrphanedImages()
            return
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard var decoded = try? decoder.decode([ClipboardItem].self, from: data) else {
            items = []
            cleanupOrphanedImages()
            return
        }

        if !settings.persistUnpinnedOnRestart {
            let dropped = decoded.filter { !$0.isPinned }
            for item in dropped {
                removeImageFileIfNeeded(for: item)
            }
            decoded.removeAll { !$0.isPinned }
        }

        items = decoded
        evictUnpinnedBeyondLimit()
        cleanupOrphanedImages()
        save()
    }

    public func addText(_ text: String, rtfData: Data? = nil, htmlString: String? = nil) {
        guard !text.isEmpty else { return }

        let kind: ClipboardContentKind = (rtfData != nil || htmlString != nil) ? .richText : .text
        let hash = ClipboardItem.hashText(text, rtfData: rtfData, htmlString: htmlString)

        if promoteDuplicateIfPresent(contentHash: hash) {
            save()
            return
        }

        let item = ClipboardItem(
            kind: kind,
            createdAt: Date(),
            isPinned: false,
            plainText: text,
            rtfData: rtfData,
            htmlString: htmlString,
            contentHash: hash
        )
        insertNewItem(item)
    }

    public func addImage(pngData: Data, width: Int, height: Int) {
        guard !pngData.isEmpty, pngData.count <= Self.maxImageByteCount else { return }

        let hash = ClipboardItem.hashImage(pngData)
        if promoteDuplicateIfPresent(contentHash: hash) {
            save()
            return
        }

        ensureDirectoriesExist()
        let id = UUID()
        let fileName = "\(id.uuidString).png"
        let destination = imagesDirectory.appendingPathComponent(fileName, isDirectory: false)

        do {
            try pngData.write(to: destination, options: .atomic)
        } catch {
            return
        }

        let item = ClipboardItem(
            id: id,
            kind: .image,
            createdAt: Date(),
            isPinned: false,
            imageFileName: fileName,
            imageWidth: width,
            imageHeight: height,
            imageByteCount: pngData.count,
            contentHash: hash
        )
        insertNewItem(item)
    }

    public func addFileURLs(_ urls: [URL]) {
        let paths = urls.map(\.path).filter { !$0.isEmpty }
        guard !paths.isEmpty else { return }

        let hash = ClipboardItem.hashFilePaths(paths)
        if promoteDuplicateIfPresent(contentHash: hash) {
            save()
            return
        }

        let item = ClipboardItem(
            kind: .fileURL,
            createdAt: Date(),
            isPinned: false,
            filePaths: paths,
            contentHash: hash
        )
        insertNewItem(item)
    }

    public func togglePin(id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isPinned.toggle()
        evictUnpinnedBeyondLimit()
        save()
    }

    public func delete(id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let removed = items.remove(at: index)
        removeImageFileIfNeeded(for: removed)
        save()
    }

    public func clearUnpinned() {
        let removed = items.filter { !$0.isPinned }
        guard !removed.isEmpty else { return }
        for item in removed {
            removeImageFileIfNeeded(for: item)
        }
        items.removeAll { !$0.isPinned }
        save()
    }

    public func clearAllIncludingPinned() {
        for item in items {
            removeImageFileIfNeeded(for: item)
        }
        items.removeAll()
        save()
    }

    public func trimToHistoryLimit() {
        evictUnpinnedBeyondLimit()
        save()
    }

    public func filteredItems(query: String) -> [ClipboardItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return items }
        return items.filter { $0.matches(query: trimmed) }
    }

    public func imageURL(for item: ClipboardItem) -> URL? {
        guard let fileName = item.imageFileName else { return nil }
        return imagesDirectory.appendingPathComponent(fileName, isDirectory: false)
    }

    public func loadImageData(for item: ClipboardItem) -> Data? {
        guard let url = imageURL(for: item) else { return nil }
        return try? Data(contentsOf: url)
    }

    private func insertNewItem(_ item: ClipboardItem) {
        items.insert(item, at: 0)
        evictUnpinnedBeyondLimit()
        save()
    }

    private func promoteDuplicateIfPresent(contentHash: String) -> Bool {
        guard let existingIndex = items.firstIndex(where: { $0.contentHash == contentHash }) else {
            return false
        }
        var existing = items.remove(at: existingIndex)
        existing.createdAt = Date()
        items.insert(existing, at: 0)
        return true
    }

    private func evictUnpinnedBeyondLimit() {
        let limit = max(1, settings.maxUnpinnedItems)
        var unpinnedCount = items.reduce(0) { $0 + ($1.isPinned ? 0 : 1) }
        guard unpinnedCount > limit else { return }

        var index = items.count - 1
        while index >= 0 && unpinnedCount > limit {
            if !items[index].isPinned {
                let removed = items.remove(at: index)
                removeImageFileIfNeeded(for: removed)
                unpinnedCount -= 1
            }
            index -= 1
        }
    }

    private func removeImageFileIfNeeded(for item: ClipboardItem) {
        guard let url = imageURL(for: item) else { return }
        try? fileManager.removeItem(at: url)
    }

    private func cleanupOrphanedImages() {
        guard let files = try? fileManager.contentsOfDirectory(at: imagesDirectory, includingPropertiesForKeys: nil) else {
            return
        }
        let activeFileNames = Set(items.compactMap(\.imageFileName))
        for fileURL in files where !activeFileNames.contains(fileURL.lastPathComponent) {
            try? fileManager.removeItem(at: fileURL)
        }
    }

    private func ensureDirectoriesExist() {
        try? fileManager.createDirectory(at: storageDirectory, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
    }

    private func save() {
        ensureDirectoriesExist()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(items) else { return }
        try? data.write(to: historyFileURL, options: .atomic)
    }
}
