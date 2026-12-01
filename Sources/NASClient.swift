import Foundation
import AMSMB2

/// All paths are share-relative. Symbolic links are not followed during recursion.
actor NASClient {
    private let client: SMB2Manager
    let settings: NASSettings
    init(settings: NASSettings, password: String) throws {
        try settings.validate()
        guard let url = URL(string: "smb://\(settings.host)"), let manager = SMB2Manager(url: url, domain: settings.domain,
            credential: URLCredential(user: settings.username.isEmpty ? "guest" : settings.username,
            password: password, persistence: .forSession)) else { throw AppError.message("Ungültige NAS-Adresse.") }
        self.settings = settings; client = manager; client.timeout = 30
    }
    func connect() async throws { try await client.connectShare(name: settings.share) }
    func list(_ path: String) async throws -> [[URLResourceKey: Any]] { try await client.contentsOfDirectory(atPath: path) }
    func scan(strict: Bool = false, progress: @escaping @Sendable (Video) async -> Void) async throws -> [Video] {
        var stack = [NASPath.join(settings.root)], visited = Set<String>(), found: [Video] = []
        let excluded = NASPath.join(settings.metadataFolder)
        while let folder = stack.popLast() {
            try Task.checkCancellation()
            guard visited.insert(folder).inserted else { continue }
            let entries = try await client.contentsOfDirectory(atPath: folder)
            for entry in entries {
                try Task.checkCancellation()
                guard let name = entry[.nameKey] as? String else {
                    if strict { throw AppError.message("Unvollständiger NAS-Verzeichniseintrag. Cleanup wird nicht ausgeführt.") }
                    continue
                }
                if name == "." || name == ".." { continue }
                if strict && (name.contains("/") || name.contains("\\")) {
                    throw AppError.message("Unsicherer NAS-Verzeichniseintrag. Cleanup wird nicht ausgeführt.")
                }
                let path = NASPath.join(folder, name)
                if path == excluded || name.hasPrefix(".") { continue }
                let type = entry[.fileResourceTypeKey] as? URLFileResourceType
                if strict && type == nil { throw AppError.message("Dateityp nicht lesbar: \(path). Cleanup wird nicht ausgeführt.") }
                if type == .directory { stack.append(path) }
                else if type == .regular, NASPath.videoExtensions.contains((name as NSString).pathExtension.lowercased()) {
                    let v = Video(path: path, size: (entry[.fileSizeKey] as? NSNumber)?.int64Value ?? (entry[.fileSizeKey] as? Int64 ?? 0),
                        modified: entry[.contentModificationDateKey] as? Date ?? .distantPast)
                    found.append(v); await progress(v)
                }
            }
        }
        return found
    }
    private func ensureDirectory(_ path: String) async throws {
        var partial = ""
        for component in path.split(separator: "/") {
            partial = NASPath.join(partial, String(component))
            do { try await client.createDirectory(atPath: partial) }
            catch {
                let attributes = try await client.attributesOfItem(atPath: partial)
                guard attributes[.fileResourceTypeKey] as? URLFileResourceType == .directory else { throw error }
            }
        }
    }
    private func recordDirectory(_ path: String) -> String {
        NASPath.join(settings.metadataFolder, stableKey(settings.identity), stableKey(path))
    }
    /// List every ancestor; only a successful listing can establish absence.
    /// Permission/network errors are never interpreted as a missing video.
    private func videoExists(_ path: String) async throws -> Bool {
        var parent = ""
        for component in path.split(separator: "/").map(String.init) {
            try Task.checkCancellation()
            let entries = try await client.contentsOfDirectory(atPath: parent)
            guard let entry = entries.first(where: { $0[.nameKey] as? String == component }) else { return false }
            guard let type = entry[.fileResourceTypeKey] as? URLFileResourceType,
                  type == .directory || type == .regular else {
                throw AppError.message("Cleanup: Dateityp nicht sicher prüfbar: \(path)")
            }
            parent = NASPath.join(parent, component)
        }
        return true
    }
    private func cleanupSignature(_ entries: [[URLResourceKey: Any]]) -> [String] {
        entries.compactMap { entry in
            guard let name = entry[.nameKey] as? String, name != ".", name != ".." else { return nil }
            return "\(name)|\(String(describing: entry[.fileResourceTypeKey]))|\(String(describing: entry[.fileSizeKey]))|\(String(describing: entry[.contentModificationDateKey]))"
        }.sorted()
    }
    /// Called only after a complete, strict recursive scan and successful catalog save.
    /// Preflight all owned records before deleting; never recursively delete a directory.
    func cleanupMetadata(livePaths: Set<String>, directFolder: String? = nil, progress: @escaping @Sendable (String) async -> Void) async throws -> String {
        guard try await hasMetadataRoot() else { return "Cleanup: keine NAS-Metadaten vorhanden · Katalog aktualisiert" }
        let base = NASPath.join(settings.metadataFolder, stableKey(settings.identity))
        let directories = try await recordDirectories()
        struct Candidate {
            let folder: String
            let path: String
            let files: [String]
            let signature: [String]
        }
        var candidates: [Candidate] = []
        var skipped = 0
        var protectedImages = Set<String>()
        for key in directories.sorted() {
            try Task.checkCancellation()
            guard key.count == 64, key.allSatisfy({ $0.isHexDigit }) else { skipped += 1; continue }
            let folder = NASPath.join(base, key)
            let entries = try await client.contentsOfDirectory(atPath: folder)
            let files = entries.compactMap { $0[.nameKey] as? String }.filter { $0 != "." && $0 != ".." }
            guard entries.allSatisfy({ entry in
                let name = entry[.nameKey] as? String
                return name == "." || name == ".." || (name != nil && entry[.fileResourceTypeKey] as? URLFileResourceType == .regular)
            }) else { skipped += 1; continue }
            let revisions = files.filter { $0.hasSuffix(".json") && !$0.hasPrefix(".") }
            guard !revisions.isEmpty else { skipped += 1; continue }
            var records: [FilmRecord] = []
            for filename in revisions {
                let data = try await read(NASPath.join(folder, filename), maximum: 2_000_000)
                // Corrupt or foreign data stops preflight before the first deletion.
                let record = try JSONDecoder().decode(FilmRecord.self, from: data)
                guard record.version == 1, record.library == settings.identity, stableKey(record.path) == key else {
                    throw AppError.message("Cleanup: fremder oder unbekannter Metadatensatz in \(folder). Nichts gelöscht.")
                }
                records.append(record)
            }
            guard let record = records.first, records.allSatisfy({ $0.path == record.path }) else {
                throw AppError.message("Cleanup: widersprüchliche Metadaten. Nichts gelöscht.")
            }
            let isLive = livePaths.contains(record.path)
            if isLive || !MetadataCleanupPolicy.covers(record.path, settings: settings, directFolder: directFolder) {
                for record in records { if let image = record.imageFile { protectedImages.insert(image) } }
                if !isLive { skipped += 1 }
                continue
            }
            let ownedImages = Set(records.compactMap(\.imageFile))
            let known = files.allSatisfy { filename in
                if revisions.contains(filename) { return true }
                return filename.hasSuffix(".jpg")
                    && UUID(uuidString: String(filename.dropLast(4))) != nil
                    && ownedImages.contains(NASPath.join(folder, filename))
            }
            // Preserve unknown files and in-flight writes instead of guessing ownership.
            guard known else { skipped += 1; continue }
            if try await videoExists(record.path) { skipped += 1; continue }
            candidates.append(Candidate(folder: folder, path: record.path, files: files, signature: cleanupSignature(entries)))
        }
        var deleted = 0
        await progress("Cleanup: Prüfung abgeschlossen · \(candidates.count) verwaiste Einträge · 0 gelöscht")
        for candidate in candidates {
            try Task.checkCancellation()
            if candidate.files.contains(where: { protectedImages.contains(NASPath.join(candidate.folder, $0)) }) { skipped += 1; continue }
            let current = try await client.contentsOfDirectory(atPath: candidate.folder)
            guard cleanupSignature(current) == candidate.signature else { skipped += 1; continue }
            // Recheck just before deletion, including files that reappeared since the scan.
            if try await videoExists(candidate.path) { skipped += 1; continue }
            for filename in candidate.files {
                try Task.checkCancellation()
                try await client.removeFile(atPath: NASPath.join(candidate.folder, filename))
            }
            // A concurrent new file makes rmdir fail; it is never recursively erased.
            try await client.removeDirectory(atPath: candidate.folder, recursive: false)
            deleted += 1
            await progress("Cleanup: \(deleted) verwaiste Einträge gelöscht · \(skipped) zur Sicherheit beibehalten")
        }
        return "Cleanup abgeschlossen: \(deleted) verwaiste Einträge gelöscht · \(skipped) zur Sicherheit beibehalten · Katalog aktualisiert"
    }
    func hasMetadataRoot() async throws -> Bool {
        let parent = (NASPath.join(settings.metadataFolder) as NSString).deletingLastPathComponent
        let leaf = (NASPath.join(settings.metadataFolder) as NSString).lastPathComponent
        return try await client.contentsOfDirectory(atPath: parent).contains { $0[.nameKey] as? String == leaf }
    }
    /// A scan-local directory snapshot avoids listing every film folder for
    /// every record. Interactive editing uses a fresh listing via the default.
    func recordDirectories() async throws -> Set<String> {
        let key = stableKey(settings.identity)
        let roots = try await client.contentsOfDirectory(atPath: settings.metadataFolder)
        guard roots.contains(where: { $0[.nameKey] as? String == key }) else { return [] }
        let films = try await client.contentsOfDirectory(atPath: NASPath.join(settings.metadataFolder, key))
        return Set(films.compactMap { $0[.nameKey] as? String })
    }
    func loadRecord(_ path: String, directorySnapshot: Set<String>? = nil) async throws -> FilmRecord? {
        let directories: Set<String>
        if let directorySnapshot { directories = directorySnapshot }
        else { directories = try await recordDirectories() }
        guard directories.contains(stableKey(path)) else { return nil }
        let folder = recordDirectory(path)
        let entries = try await client.contentsOfDirectory(atPath: folder)
        let names = entries.compactMap { $0[.nameKey] as? String }.filter { $0.hasSuffix(".json") && !$0.hasPrefix(".") }.sorted()
        guard let name = names.last else { return nil }
        let data = try await read(NASPath.join(folder, name), maximum: 2_000_000)
        let record = try JSONDecoder().decode(FilmRecord.self, from: data)
        guard record.version == 1, record.library == settings.identity, record.path == path else { throw AppError.message("Unpassende oder unbekannte Filminformationen auf dem NAS.") }
        return record
    }
    /// Commit immutable revisions by same-directory rename. Older revisions stay recoverable.
    func saveRecord(_ value: FilmRecord, image: Data?) async throws -> FilmRecord {
        let folder = recordDirectory(value.path)
        try await ensureDirectory(folder)
        var record = value; record.modified = Date(); record.revision = UUID().uuidString
        if let image {
            guard image.count <= 30_000_000 else { throw AppError.message("Bild ist zu groß (maximal 30 MB).") }
            let filename = UUID().uuidString + ".jpg"
            try await commit(image, to: NASPath.join(folder, filename))
            record.imageFile = NASPath.join(folder, filename)
        }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(record)
        let committedRecord = try JSONDecoder().decode(FilmRecord.self, from: data)
        let existing = try await client.contentsOfDirectory(atPath: folder)
        let lastTick = existing.compactMap { $0[.nameKey] as? String }.compactMap { Int64($0.prefix(20)) }.max() ?? 0
        let tick = max(Int64(Date().timeIntervalSince1970 * 1_000_000), lastTick + 1)
        let revision = String(format: "%020lld", tick) + "-" + UUID().uuidString + ".json"
        try await commit(data, to: NASPath.join(folder, revision))
        return committedRecord
    }
    private func commit(_ data: Data, to destination: String) async throws {
        let temp = NASPath.join((destination as NSString).deletingLastPathComponent, ".pending-" + UUID().uuidString)
        do {
            try await client.write(data: data, toPath: temp, progress: nil)
            let verified = try await read(temp, maximum: data.count + 1)
            guard data == verified else { throw AppError.message("NAS-Schreibprüfung fehlgeschlagen.") }
            try await client.moveItem(atPath: temp, toPath: destination)
        } catch { try? await client.removeFile(atPath: temp); throw error }
    }
    func read(_ path: String, maximum: Int = 30_000_000) async throws -> Data {
        let data: Data = try await client.contents(atPath: path, range: 0..<Int64(maximum + 1), progress: nil)
        guard data.count <= maximum else { throw AppError.message("NAS-Datei überschreitet die zulässige Größe.") }
        return data
    }
    func download(_ video: Video, to url: URL, progress: @escaping @Sendable (Double) -> Void) async throws {
        try await client.downloadItem(atPath: video.path, to: url, progress: { bytes, total in
            progress(total > 0 ? Double(bytes) / Double(total) : 0)
            return !Task.isCancelled
        })
        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        guard (attrs[.size] as? NSNumber)?.int64Value == video.size else { throw AppError.message("Download unvollständig oder Videodatei währenddessen geändert.") }
        let after = try await client.attributesOfItem(atPath: video.path)
        if let date = after[.contentModificationDateKey] as? Date, date != video.modified {
            throw AppError.message("Videodatei wurde während des Downloads geändert. Bitte NAS erneut abgleichen.")
        }
    }
    func validatePreview(_ video: Video) async throws {
        let attrs = try await client.attributesOfItem(atPath: video.path)
        let size = (attrs[.fileSizeKey] as? NSNumber)?.int64Value ?? 0
        guard size == video.size,
              (attrs[.contentModificationDateKey] as? Date) == video.modified else {
            throw AppError.message("Videodatei wurde geändert. Bitte zuerst erneut abgleichen.")
        }
    }
    func previewBytes(_ video: Video, range: Range<Int64>) async throws -> Data {
        try Task.checkCancellation()
        guard range.lowerBound >= 0, range.upperBound <= video.size,
              range.count <= 262_144 else { throw AppError.message("Ungültiger Video-Lesebereich.") }
        let data: Data = try await client.contents(atPath: video.path, range: range, progress: nil)
        try Task.checkCancellation()
        guard data.count == range.count else { throw AppError.message("Video-Lesebereich ist unvollständig. Bitte NAS-Verbindung prüfen.") }
        return data
    }
}
