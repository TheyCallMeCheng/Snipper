import AppKit
import Combine
import Foundation

public struct ReleaseInfo: Equatable, Sendable {
    public let version: String
    public let tagName: String
    public let releaseNotes: String
    public let htmlURL: URL
    public let zipAssetURL: URL?
    public let dmgAssetURL: URL?

    public init(
        version: String,
        tagName: String,
        releaseNotes: String,
        htmlURL: URL,
        zipAssetURL: URL?,
        dmgAssetURL: URL?
    ) {
        self.version = version
        self.tagName = tagName
        self.releaseNotes = releaseNotes
        self.htmlURL = htmlURL
        self.zipAssetURL = zipAssetURL
        self.dmgAssetURL = dmgAssetURL
    }
}

public enum UpdateState: Equatable, Sendable {
    case idle
    case checking
    case upToDate(currentVersion: String)
    case updateAvailable(ReleaseInfo)
    case downloading
    case installing
    case failed(String)
}

public enum VersionComparator {
    public static func normalize(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            trimmed.removeFirst()
        }
        return trimmed
    }

    public static func isNewer(_ candidate: String, than current: String) -> Bool {
        let lhs = numericComponents(from: candidate)
        let rhs = numericComponents(from: current)
        let maxCount = max(lhs.count, rhs.count)

        for idx in 0..<maxCount {
            let l = idx < lhs.count ? lhs[idx] : 0
            let r = idx < rhs.count ? rhs[idx] : 0
            if l != r {
                return l > r
            }
        }
        return false
    }

    private static func numericComponents(from raw: String) -> [Int] {
        let normalized = normalize(raw)
        let core = normalized.split(separator: "-", maxSplits: 1).first.map(String.init) ?? normalized
        return core.split(separator: ".").map { Int($0) ?? 0 }
    }
}

public enum UpdateError: LocalizedError {
    case invalidURL
    case badServerResponse(statusCode: Int)
    case invalidReleasePayload
    case missingAppInArchive
    case verificationFailed

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid update URL."
        case .badServerResponse(let statusCode):
            return "Server returned HTTP \(statusCode)."
        case .invalidReleasePayload:
            return "Could not parse release metadata."
        case .missingAppInArchive:
            return "Snipper.app was not found inside the update archive."
        case .verificationFailed:
            return "Code signature verification failed for the downloaded update."
        }
    }
}

private struct GitHubReleasePayload: Decodable {
    struct Asset: Decodable {
        let name: String
        let browserDownloadURL: URL

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
        }
    }

    let tagName: String
    let body: String?
    let htmlURL: URL
    let assets: [Asset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case body
        case htmlURL = "html_url"
        case assets
    }
}

@MainActor
public final class UpdateService: ObservableObject {
    @Published public private(set) var state: UpdateState = .idle

    public let repository: String
    private let session: URLSession

    public var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    public var availableRelease: ReleaseInfo? {
        if case .updateAvailable(let release) = state {
            return release
        }
        return nil
    }

    public init(repository: String = "TheyCallMeCheng/Snipper", session: URLSession = .shared) {
        self.repository = repository
        self.session = session
    }

    public static func parseGitHubReleaseJSON(_ data: Data) throws -> ReleaseInfo {
        let decoded = try JSONDecoder().decode(GitHubReleasePayload.self, from: data)
        let version = VersionComparator.normalize(decoded.tagName)
        guard !version.isEmpty else {
            throw UpdateError.invalidReleasePayload
        }

        let zipAssets = decoded.assets.filter { $0.name.lowercased().hasSuffix(".zip") }
        let preferredZip = zipAssets.first { $0.name.lowercased().contains("arm64") } ?? zipAssets.first

        let dmgAssets = decoded.assets.filter { $0.name.lowercased().hasSuffix(".dmg") }
        let preferredDmg = dmgAssets.first { $0.name.lowercased().contains("arm64") } ?? dmgAssets.first

        return ReleaseInfo(
            version: version,
            tagName: decoded.tagName,
            releaseNotes: decoded.body ?? "",
            htmlURL: decoded.htmlURL,
            zipAssetURL: preferredZip?.browserDownloadURL,
            dmgAssetURL: preferredDmg?.browserDownloadURL
        )
    }

    public func checkForUpdates(silent: Bool = false) async {
        guard let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest") else {
            if !silent {
                state = .failed(UpdateError.invalidURL.localizedDescription)
            }
            return
        }

        if !silent {
            state = .checking
        }

        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Snipper/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw UpdateError.invalidReleasePayload
            }

            if httpResponse.statusCode == 404 {
                state = silent ? .idle : .upToDate(currentVersion: currentVersion)
                return
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                throw UpdateError.badServerResponse(statusCode: httpResponse.statusCode)
            }

            let release = try Self.parseGitHubReleaseJSON(data)
            if VersionComparator.isNewer(release.version, than: currentVersion) {
                state = .updateAvailable(release)
            } else {
                state = silent ? .idle : .upToDate(currentVersion: currentVersion)
            }
        } catch {
            if silent {
                state = .idle
            } else {
                state = .failed(error.localizedDescription)
            }
        }
    }

    public func installUpdate(_ release: ReleaseInfo) async {
        let currentAppURL = Bundle.main.bundleURL
        let parentDir = currentAppURL.deletingLastPathComponent()
        let canReplaceInPlace = currentAppURL.pathExtension == "app"
            && FileManager.default.isWritableFile(atPath: parentDir.path)

        guard canReplaceInPlace, let zipURL = release.zipAssetURL else {
            NSWorkspace.shared.open(release.htmlURL)
            return
        }

        do {
            state = .downloading
            let (downloadedTempURL, response) = try await session.download(from: zipURL)
            if let httpResponse = response as? HTTPURLResponse,
               !(200...299).contains(httpResponse.statusCode) {
                throw UpdateError.badServerResponse(statusCode: httpResponse.statusCode)
            }

            state = .installing
            let workDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("SnipperUpdate-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: workDir, withIntermediateDirectories: true)

            let zipCopyURL = workDir.appendingPathComponent("Snipper.zip")
            try FileManager.default.moveItem(at: downloadedTempURL, to: zipCopyURL)

            let extractDir = workDir.appendingPathComponent("extracted", isDirectory: true)
            try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)

            let dittoExit = try await runProcess(
                executablePath: "/usr/bin/ditto",
                arguments: ["-x", "-k", zipCopyURL.path, extractDir.path]
            )
            guard dittoExit == 0 else {
                throw UpdateError.missingAppInArchive
            }

            let extractedAppURL = extractDir.appendingPathComponent("Snipper.app")
            guard FileManager.default.fileExists(atPath: extractedAppURL.path) else {
                throw UpdateError.missingAppInArchive
            }

            let verifyExit = try await runProcess(
                executablePath: "/usr/bin/codesign",
                arguments: ["--verify", "--deep", "--strict", extractedAppURL.path]
            )
            guard verifyExit == 0 else {
                throw UpdateError.verificationFailed
            }

            let scriptURL = workDir.appendingPathComponent("apply_update.sh")
            let pid = ProcessInfo.processInfo.processIdentifier
            let bundleID = Bundle.main.bundleIdentifier ?? "com.snipper.app"
            let scriptContent = """
            #!/usr/bin/env bash
            set -euo pipefail
            PID=\(pid)
            while kill -0 "$PID" 2>/dev/null; do
                sleep 0.2
            done
            rm -rf \(shellQuoted(currentAppURL.path))
            /usr/bin/ditto \(shellQuoted(extractedAppURL.path)) \(shellQuoted(currentAppURL.path))
            /usr/bin/xattr -cr \(shellQuoted(currentAppURL.path)) || true
            if /usr/bin/codesign -dvv \(shellQuoted(currentAppURL.path)) 2>&1 | /usr/bin/grep -q "Signature=adhoc"; then
                /usr/bin/tccutil reset Accessibility \(shellQuoted(bundleID)) || true
            fi
            /usr/bin/open \(shellQuoted(currentAppURL.path))
            rm -rf \(shellQuoted(workDir.path))
            """
            try scriptContent.write(to: scriptURL, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

            let relauncher = Process()
            relauncher.executableURL = URL(fileURLWithPath: "/bin/bash")
            relauncher.arguments = [scriptURL.path]
            try relauncher.run()

            NSApp.terminate(nil)
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    private func runProcess(executablePath: String, arguments: [String]) async throws -> Int32 {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executablePath)
            process.arguments = arguments
            process.terminationHandler = { finished in
                continuation.resume(returning: finished.terminationStatus)
            }
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private func shellQuoted(_ path: String) -> String {
        "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
