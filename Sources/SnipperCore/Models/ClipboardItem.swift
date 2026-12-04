import CryptoKit
import Foundation

public enum ClipboardContentKind: String, Codable, Equatable, Sendable {
    case text
    case richText
    case image
    case fileURL
}

public struct ClipboardItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let kind: ClipboardContentKind
    public var createdAt: Date
    public var isPinned: Bool

    public let plainText: String?
    public let rtfData: Data?
    public let htmlString: String?

    public let imageFileName: String?
    public let imageWidth: Int?
    public let imageHeight: Int?
    public let imageByteCount: Int?

    public let filePaths: [String]?
    public let contentHash: String

    public init(
        id: UUID = UUID(),
        kind: ClipboardContentKind,
        createdAt: Date = Date(),
        isPinned: Bool = false,
        plainText: String? = nil,
        rtfData: Data? = nil,
        htmlString: String? = nil,
        imageFileName: String? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        imageByteCount: Int? = nil,
        filePaths: [String]? = nil,
        contentHash: String
    ) {
        self.id = id
        self.kind = kind
        self.createdAt = createdAt
        self.isPinned = isPinned
        self.plainText = plainText
        self.rtfData = rtfData
        self.htmlString = htmlString
        self.imageFileName = imageFileName
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.imageByteCount = imageByteCount
        self.filePaths = filePaths
        self.contentHash = contentHash
    }

    public func previewText(language: AppLanguage = .system) -> String {
        switch kind {
        case .text, .richText:
            let raw = plainText ?? ""
            let collapsed = raw
                .replacingOccurrences(of: "\r\n", with: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if collapsed.isEmpty {
                return raw.isEmpty ? L10n.string("item.empty", language: language) : raw
            }
            return collapsed
        case .image:
            return dimensionsLabel ?? L10n.string("item.image", language: language)
        case .fileURL:
            guard let filePaths, !filePaths.isEmpty else {
                return L10n.string("item.file", language: language)
            }
            let names = filePaths.map { URL(fileURLWithPath: $0).lastPathComponent }
            if names.count == 1 {
                return names[0]
            }
            return L10n.format("item.more_files_format", language: language, names[0], names.count - 1)
        }
    }

    public var secondaryText: String? {
        switch kind {
        case .fileURL:
            guard let filePaths, let first = filePaths.first else { return nil }
            if filePaths.count == 1 {
                return URL(fileURLWithPath: first).deletingLastPathComponent().path
            }
            return filePaths.dropFirst().prefix(2).map { URL(fileURLWithPath: $0).lastPathComponent }.joined(separator: ", ")
        case .image:
            return formattedByteSize
        case .text, .richText:
            return nil
        }
    }

    public var badgeLabel: String? {
        switch kind {
        case .text:
            return nil
        case .richText:
            if rtfData != nil { return "RTF" }
            if htmlString != nil { return "HTML" }
            return "RICH"
        case .image:
            return "IMG"
        case .fileURL:
            return "FILE"
        }
    }

    public var dimensionsLabel: String? {
        guard let imageWidth, let imageHeight else { return nil }
        return "\(imageWidth) × \(imageHeight)"
    }

    public var formattedByteSize: String? {
        guard let imageByteCount else { return nil }
        return ByteCountFormatter.string(fromByteCount: Int64(imageByteCount), countStyle: .file)
    }

    public func matches(query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        let lowered = trimmed.lowercased()

        if let plainText, plainText.lowercased().contains(lowered) {
            return true
        }
        if let filePaths, filePaths.contains(where: { $0.lowercased().contains(lowered) }) {
            return true
        }
        if let badgeLabel, badgeLabel.lowercased().contains(lowered) {
            return true
        }
        if let dimensionsLabel, dimensionsLabel.lowercased().contains(lowered) {
            return true
        }
        return false
    }

    public static func hashText(_ text: String, rtfData: Data?, htmlString: String?) -> String {
        var hasher = SHA256()
        hasher.update(data: Data("TEXT:".utf8))
        hasher.update(data: Data(text.utf8))
        if let rtfData {
            hasher.update(data: Data("|RTF:".utf8))
            hasher.update(data: rtfData)
        }
        if let htmlString {
            hasher.update(data: Data("|HTML:".utf8))
            hasher.update(data: Data(htmlString.utf8))
        }
        return hexString(hasher.finalize())
    }

    public static func hashImage(_ pngData: Data) -> String {
        var hasher = SHA256()
        hasher.update(data: Data("IMG:".utf8))
        hasher.update(data: pngData)
        return hexString(hasher.finalize())
    }

    public static func hashFilePaths(_ paths: [String]) -> String {
        var hasher = SHA256()
        hasher.update(data: Data("FILE:".utf8))
        for path in paths {
            hasher.update(data: Data(path.utf8))
            hasher.update(data: Data([0]))
        }
        return hexString(hasher.finalize())
    }

    private static func hexString(_ digest: SHA256.Digest) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }
}
