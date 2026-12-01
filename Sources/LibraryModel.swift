import Foundation
import SwiftUI
import AVFoundation
import UIKit

@MainActor
final class LibraryModel: ObservableObject {
    @Published var settings: NASSettings
    @Published var videos: [Video] = []
    @Published var selected: String?
    @Published var status = "Gespeicherten Katalog laden …"
    @Published var scanReport = ""
    @Published private(set) var cleanupReport = ""
    @Published var playbackReport = "Noch keine Wiedergabe geprüft."
    @Published var error: String?
    @Published var busy = false
    @Published private(set) var scanning = false
    @Published var connected = false
    @Published var downloadProgress: Double?
    @Published var playback: PlaybackSession?
    @Published var imageRevision = 0
    private let artworkCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 24 * 1024 * 1024
        cache.countLimit = 24
        return cache
    }()
    private var catalog: Catalog?
    private var service: NASClient?
    private var scanTask: Task<Void, Never>?
    private var scanFoundCount = 0
    @Published private(set) var folderRefreshing = false
    @Published private(set) var metadataLoading = false
    @Published private(set) var folderDirectories: [String: [String]] = [:]
    @Published private(set) var folderVideoPaths: [String: Set<String>] = [:]
    private var folderRefreshTimes: [String: Date] = [:]
    private var folderGeneration = UUID()
    private var metadataTask: Task<Void, Never>?
    private var metadataQueue: [String] = []
    private var folderCleanupQueue: [String: Set<String>] = [:]
    private var metadataGeneration = UUID()

    /// Transient queue only: no first-seen dates or metadata schema changes.
    private func pauseFolderWork() async {
        folderGeneration = UUID()
        folderRefreshing = false
        metadataGeneration = UUID()
        let task = metadataTask
        task?.cancel()
        await task?.value
        metadataTask = nil
    }

    func refreshFolder(_ path: String) async {
        guard settings.isConfigured, !busy else { return }
        let folder = NASPath.join(path), root = NASPath.join(settings.root)
        guard root.isEmpty || folder == root || folder.hasPrefix(root + "/"),
              !folder.split(separator: "/").contains("..") else { return }
        if let checked = folderRefreshTimes[folder], Date().timeIntervalSince(checked) < 10 { return }
        let generation = UUID(), configuration = settings
        folderGeneration = generation
        folderRefreshing = true
        defer { if folderGeneration == generation { folderRefreshing = false } }
        do {
            // Separate read-only listing connection: no TMDB or image IO before publication.
            let client = try NASClient(settings: configuration, password: Secrets.read("nas:" + configuration.identity))
            try await client.connect()
            let listing = try await client.list(folder)
            try Task.checkCancellation()
            guard generation == folderGeneration, settings == configuration, !busy else { return }
            var discovered: [Video] = [], directories: [String] = []
            for entry in listing {
                guard let name = entry[.nameKey] as? String,
                      !name.contains("/"), !name.contains("\\") else {
                    throw AppError.message("Unvollständige Ordnerliste; bisherige Anzeige bleibt erhalten.")
                }
                if name.hasPrefix(".") { continue }
                guard entry[.fileResourceTypeKey] as? URLFileResourceType != nil else {
                    throw AppError.message("Dateityp nicht lesbar; bisherige Anzeige bleibt erhalten.")
                }
                let file = NASPath.join(folder, name)
                guard file != NASPath.join(configuration.metadataFolder) else { continue }
                if entry[.fileResourceTypeKey] as? URLFileResourceType == .directory { directories.append(file) }
                else if entry[.fileResourceTypeKey] as? URLFileResourceType == .regular,
                        NASPath.videoExtensions.contains((name as NSString).pathExtension.lowercased()) {
                    discovered.append(Video(path: file,
                        size: (entry[.fileSizeKey] as? NSNumber)?.int64Value ?? 0,
                        modified: entry[.contentModificationDateKey] as? Date ?? .distantPast))
                }
            }
            // Refresh only local file facts, retaining all record fields and resume positions.
            // This also lets an unfinished copy be retried after its final size is reached.
            for file in discovered {
                if let index = videos.firstIndex(where: { $0.path == file.path }) {
                    if videos[index].size != file.size || videos[index].modified != file.modified {
                        videos[index].duration = nil
                    }
                    videos[index].size = file.size
                    videos[index].modified = file.modified
                }
            }
            let known = Set(videos.map(\.path))
            let fresh = discovered.filter { !known.contains($0.path) }
            // A complete listing is authoritative only for direct videos in this folder.
            let live = Set(discovered.map(\.path))
            let removed = Set(videos.filter { $0.parent == folder && !live.contains($0.path) }.map(\.path))
            videos = DirectoryTitles.applying(to: videos.filter { !removed.contains($0.path) } + fresh)
            metadataQueue.removeAll { removed.contains($0) }
            if let selected, removed.contains(selected) { self.selected = discovered.first?.id }
            folderVideoPaths[folder] = Set(discovered.map(\.path))
            folderDirectories[folder] = directories.sorted()
            folderRefreshTimes[folder] = Date()
            connected = true
            status = "Ordner aktualisiert · \(fresh.count) neue Videos"
            try await catalog?.save(videos, library: configuration.identity)
            guard generation == folderGeneration, !Task.isCancelled else { return }
            let newPaths = fresh.map(\.path)
            let incomplete = videos.filter { $0.parent == folder && folderVideoPaths[folder]?.contains($0.path) == true && $0.record == nil }.map(\.path)
            let priority = newPaths + incomplete.filter { !newPaths.contains($0) }
            metadataQueue = priority + metadataQueue.filter { !priority.contains($0) }
            folderCleanupQueue[folder] = live
            startFolderMetadata()
        } catch is CancellationError {
            // Navigating elsewhere must not replace the new folder's status.
        } catch {
            guard generation == folderGeneration else { return }
            status = "Ordner nicht aktualisiert · Gespeicherte Einträge bleiben sichtbar: " + error.localizedDescription
            connected = false
        }
    }

    private func startFolderMetadata() {
        guard metadataTask == nil, (!metadataQueue.isEmpty || !folderCleanupQueue.isEmpty) else { return }
        let generation = metadataGeneration, configuration = settings
        metadataTask = Task {
            metadataLoading = true
            defer { metadataLoading = false; metadataTask = nil }
            while (!metadataQueue.isEmpty || !folderCleanupQueue.isEmpty), !Task.isCancelled, settings == configuration {
                if busy || playback != nil {
                    do { try await Task.sleep(nanoseconds: 250_000_000) } catch { break }
                    continue
                }
                if metadataQueue.isEmpty, let folder = folderCleanupQueue.keys.sorted().first,
                   let live = folderCleanupQueue.removeValue(forKey: folder) {
                    do {
                        let client = try NASClient(settings: configuration, password: Secrets.read("nas:" + configuration.identity))
                        try await client.connect()
                        let report = try await client.cleanupMetadata(livePaths: live, directFolder: folder) { _ in }
                        scanReport += "\n\nOrdner " + folder + ": " + report
                    } catch is CancellationError {
                        folderCleanupQueue[folder] = live
                        break
                    } catch {
                        folderRefreshTimes.removeValue(forKey: folder)
                        scanReport += "\n\nOrdner-Cleanup " + folder + ": " + error.localizedDescription
                        status = "Ordner-Cleanup nicht abgeschlossen: " + error.localizedDescription
                    }
                    continue
                }
                let path = metadataQueue.removeFirst()
                do {
                    try await enrichFolderVideo(path, configuration: configuration, generation: generation)
                } catch is CancellationError {
                    metadataQueue.insert(path, at: 0)
                    break
                } catch {
                    scanReport += "\n\nOrdner-Metadaten: \(path): \(error.localizedDescription)"
                }
            }
        }
    }

    private func enrichFolderVideo(_ path: String, configuration: NASSettings, generation: UUID) async throws {
        guard let video = videos.first(where: { $0.path == path }), video.record == nil,
              folderVideoPaths[video.parent]?.contains(path) != false else { return }
        let client = try NASClient(settings: configuration, password: Secrets.read("nas:" + configuration.identity))
        try await client.connect()
        var record: FilmRecord?
        if try await client.hasMetadataRoot() { record = try await client.loadRecord(path) }
        var image: Data?
        if record == nil, configuration.autoMetadata {
            // A second size check postpones files still being copied. Timestamps are not used to identify new files.
            try await client.validatePreview(video)
            let api = TMDB(token: Secrets.read("tmdb"))
            if case .found(let match) = try await api.automaticMatch(video.searchHint) {
                let details = try await api.details(match.id, episode: match.episode)
                var proposed = FilmRecord(library: configuration.identity, path: path)
                proposed.online = details.info; proposed.tmdbID = details.id; proposed.tmdbEpisode = match.episode
                image = try? await Self.fetchImage(details.backdrop_path ?? details.poster_path)
                try Task.checkCancellation()
                guard settings == configuration, generation == metadataGeneration, !busy,
                      videos.first(where: { $0.path == path })?.record == nil else { return }
                // Re-read authoritative metadata after online requests; never replace an existing record.
                if try await client.hasMetadataRoot() { record = try await client.loadRecord(path) }
                try Task.checkCancellation()
                if record == nil {
                    if image != nil { proposed.imageSource = "TMDB" }
                    record = try await client.saveRecord(proposed, image: image)
                } else { image = nil }
            }
        }
        try Task.checkCancellation()
        guard settings == configuration, generation == metadataGeneration else { throw CancellationError() }
        if let record, let remote = record.imageFile {
            if let image { try cacheImage(image, record: record) }
            else if !FileManager.default.fileExists(atPath: imageURL(remote).path) {
                let data = try await client.read(remote)
                try Task.checkCancellation()
                if Artwork.image(data: data) != nil { try cacheImage(data, record: record) }
            }
        }
        guard settings == configuration, generation == metadataGeneration,
              let index = videos.firstIndex(where: { $0.path == path }), videos[index].record == nil else { return }
        videos[index].record = record
        imageRevision += 1
        try await catalog?.save(videos, library: configuration.identity)
    }

    struct PlaybackSession: Identifiable {
        let id = UUID()
        let video: Video
        let client: NASClient
        let choice: PlaybackChoice
    }
    init() {
        if let data = UserDefaults.standard.data(forKey: "nasSettings"), let saved = try? JSONDecoder().decode(NASSettings.self, from: data) { settings = saved }
        else { settings = NASSettings() }
        do { catalog = try Catalog() } catch { self.error = error.localizedDescription }
    }
    func restore() async {
        do { videos = DirectoryTitles.applying(to: try await catalog?.load(settings.identity) ?? []).sorted { $0.displayTitle.localizedStandardCompare($1.displayTitle) == .orderedAscending }; selected = videos.first?.id
            status = videos.isEmpty ? "NAS in den Einstellungen einrichten und erstmals abgleichen." : "\(videos.count) Videos · Gespeicherter Katalog"
        } catch { self.error = error.localizedDescription }
    }
    private func connection() async throws -> NASClient {
        if let service { return service }
        let new = try NASClient(settings: settings, password: Secrets.read("nas:" + settings.identity))
        try await new.connect(); service = new; connected = true; return new
    }
    func configure(_ new: NASSettings, password: String, token: String) async -> Bool {
        guard !busy else { return false }; busy = true; defer { busy = false }
        await pauseFolderWork()
        defer { metadataQueue.removeAll(); folderCleanupQueue.removeAll(); folderDirectories.removeAll(); folderVideoPaths.removeAll(); folderRefreshTimes.removeAll(); startFolderMetadata() }
        do {
            try new.validate()
            if new.autoMetadata { try await TMDB(token: token).validateAccess() }
            let test = try NASClient(settings: new, password: password)
            try await test.connect(); _ = try await test.list(NASPath.join(new.root))
            try Secrets.write(password, key: "nas:" + new.identity); try Secrets.write(token, key: "tmdb")
            UserDefaults.standard.set(try JSONEncoder().encode(new), forKey: "nasSettings")
            settings = new; service = test; connected = true; await restore()
            status = "NAS verbunden · Abgleichen startet die rekursive Suche"; return true
        } catch { self.error = error.localizedDescription; return false }
    }
    func startScan() {
        guard !busy, scanTask == nil else { return }
        busy = true
        scanTask = Task { await scan(cleanup: true) }
    }
    func startMetadataCleanup() {
        guard !busy, scanTask == nil else { return }
        cleanupReport = "Cleanup: vollständiger NAS-Abgleich läuft …"
        busy = true
        scanTask = Task { await scan(cleanup: true) }
    }
    func stopScan() { guard scanTask != nil else { return }; scanTask?.cancel(); status = "Abgleich wird beendet …" }
    private func scan(cleanup: Bool = false) async {
        busy = true; scanning = true; let previous = videos
        await pauseFolderWork()
        defer { startFolderMetadata() }
        scanFoundCount = 0
        var lines: [String] = []
        var assigned = 0, skipped = 0, unresolved = 0, failures = 0
        scanReport = "Abgleich läuft …"
        defer { scanReport = lines.joined(separator: "\n\n") }
        defer { busy = false; scanning = false; scanTask = nil }
        do {
            let client = try await connection()
            let cached = Dictionary(uniqueKeysWithValues: videos.map { ($0.path, $0) })
            status = "NAS einschließlich aller Unterordner durchsuchen …"
            var found = try await client.scan(strict: cleanup) { [weak self] video in
                await self?.discovered(video, previous: cached[video.path])
            }
            found = DirectoryTitles.applying(to: found)
            videos = DirectoryTitles.applying(to: videos)
            // Stable across NAS directory enumeration order and metadata changes.
            found.sort { $0.path < $1.path }
            if settings.autoMetadata {
                lines.append("Automatischer TMDB-Abgleich für alle gefundenen Videodateien ohne Dateianzahl-Limit. Bestehende Zuordnungen und eigene Angaben bleiben erhalten.")
            }
            status = "\(found.count) Videos gefunden · Metadatenverzeichnis lesen …"
            let hasMetadata = try await client.hasMetadataRoot()
            let recordDirectories: Set<String>
            if hasMetadata { recordDirectories = try await client.recordDirectories() }
            else { recordDirectories = [] }
            var onlineAvailable = settings.autoMetadata
            if settings.autoMetadata {
                status = "\(found.count) Videos gefunden · TMDB-Zugang prüfen …"
                do { try await TMDB(token: Secrets.read("tmdb")).validateAccess() }
                catch {
                    try Task.checkCancellation()
                    onlineAvailable = false; failures += 1
                    lines.append("TMDB-Zugangsprüfung fehlgeschlagen. NAS-Katalog wird trotzdem aktualisiert.\n" + error.localizedDescription)
                }
            }
            for index in found.indices {
                try Task.checkCancellation()
                let progress = "\(index + 1)/\(found.count) · \(found[index].displayTitle)"
                let fileStarted = Date()
                status = "NAS-Metadaten lesen · " + progress
                if let old = cached[found[index].path] {
                    found[index].resume = old.resume
                    if old.size == found[index].size && old.modified == found[index].modified { found[index].duration = old.duration }
                }
                if hasMetadata { found[index].record = try await client.loadRecord(found[index].path, directorySnapshot: recordDirectories) }
                let repairID = found[index].record?.imageFile == nil ? found[index].record?.tmdbID : nil
                if onlineAvailable {
                    if found[index].record?.tmdbID != nil || found[index].record?.manual != nil {
                        skipped += 1
                        lines.append("\(found[index].path): Bestehende Zuordnung/eigene Angaben beibehalten.")
                    } else {
                        let hint = found[index].searchHint
                        status = "TMDB-Suche · " + progress
                        lines.append("\(found[index].path)\nSuche: \(hint.queries.joined(separator: " | ")) · Jahr: \(hint.year.isEmpty ? "unbekannt" : hint.year)")
                        do {
                            let api = TMDB(token: Secrets.read("tmdb"))
                            switch try await api.automaticMatch(hint) {
                            case .found(let match):
                                status = "TMDB-Filmdetails laden · " + progress
                                let details = try await api.details(match.id, episode: match.episode)
                                var record = found[index].record ?? FilmRecord(library: settings.identity, path: found[index].path)
                                record.online = details.info; record.tmdbID = details.id; record.tmdbEpisode = match.episode
                                // An image failure must not discard successfully fetched metadata.
                                var image: Data?
                                if record.imageFile == nil {
                                    status = "TMDB-Bild laden · " + progress
                                    do { image = try await Self.fetchImage(details.backdrop_path ?? details.poster_path) }
                                    catch {
                                        try Task.checkCancellation()
                                        failures += 1
                                        lines.append("Bildabruf fehlgeschlagen: \(error.localizedDescription)")
                                    }
                                }
                                if image != nil { record.imageSource = "TMDB" }
                                status = "Filminformationen auf NAS speichern · " + progress
                                record = try await client.saveRecord(record, image: image)
                                found[index].record = record
                                if let image { try cacheImage(image, record: record) }
                                assigned += 1
                                lines.append("Zugeordnet: \(details.title) · TMDB-ID \(details.id) · \(record.imageFile == nil ? "Kein Bild verfügbar" : "Bild vorhanden")")
                            case .noMatch:
                                unresolved += 1
                                lines.append("Kein ausreichend passender Titel/Jahr-Treffer. Bitte manuell zuordnen.")
                            case .yearMismatch(let matches):
                                unresolved += 1
                                lines.append("Titel gefunden, aber Jahr weicht von \(hint.year) ab: \(matches.map { $0.title + " (" + $0.year + ")" }.joined(separator: "; ")). Keine automatische Übernahme. Details bearbeiten → TMDB-Suche zeigt Treffer ohne Jahresfilter.")
                            case .ambiguous:
                                unresolved += 1
                                lines.append("Zuordnung nicht eindeutig genug: ähnliche Treffer oder zu geringe Übereinstimmung. Bitte manuell auswählen.")
                            }
                        } catch {
                            try Task.checkCancellation()
                            failures += 1
                            lines.append("Zuordnung fehlgeschlagen: \(error.localizedDescription)")
                        }
                    }
                }
                if onlineAvailable, let id = repairID, var record = found[index].record {
                    do {
                        status = "Fehlendes TMDB-Bild prüfen · " + progress
                        let details = try await TMDB(token: Secrets.read("tmdb")).details(id, episode: record.tmdbEpisode)
                        status = "Fehlendes TMDB-Bild laden · " + progress
                        if let image = try await Self.fetchImage(details.backdrop_path ?? details.poster_path) {
                            record.imageSource = "TMDB"
                            status = "Filmbild auf NAS speichern · " + progress
                            record = try await client.saveRecord(record, image: image)
                            found[index].record = record
                            try cacheImage(image, record: record)
                            lines.append("\(found[index].path): Fehlendes TMDB-Bild ergänzt.")
                        } else { lines.append("\(found[index].path): TMDB hat kein Bild für diese Zuordnung.") }
                    } catch {
                        try Task.checkCancellation()
                        failures += 1
                        lines.append("\(found[index].path): Bild konnte nicht ergänzt werden: \(error.localizedDescription)")
                    }
                }
                if let record = found[index].record, let remote = record.imageFile, !FileManager.default.fileExists(atPath: imageURL(remote).path) {
                    status = "Vorschaubild vom NAS laden · " + progress
                    let data = try await client.read(remote)
                    guard Artwork.image(data: data) != nil else { throw AppError.message("Ungültiges Vorschaubild auf dem NAS.") }
                    try cacheImage(data, record: record)
                }
                try Task.checkCancellation()
                let elapsed = Date().timeIntervalSince(fileStarted)
                if elapsed >= 5 {
                    lines.append(String(format: "%@: Verarbeitung dauerte %.1f Sekunden.", found[index].path, elapsed))
                }
                status = "Verarbeitet · " + progress
                await Task.yield()
            }
            try Task.checkCancellation()
            status = "\(found.count)/\(found.count) Videos verarbeitet · Katalog sortieren …"
            await Task.yield()
            found.sort { $0.displayTitle.localizedStandardCompare($1.displayTitle) == .orderedAscending }
            try Task.checkCancellation()
            status = "\(found.count)/\(found.count) Videos verarbeitet · Katalog speichern …"
            try await catalog?.save(found, library: settings.identity)
            folderVideoPaths.removeAll(); folderDirectories.removeAll(); folderRefreshTimes.removeAll(); folderCleanupQueue.removeAll()
            videos = found; if !found.contains(where: { $0.id == selected }) { selected = found.first?.id }
            imageRevision += 1
            let summary = settings.autoMetadata
                ? "\(videos.count) Videos · \(assigned) zugeordnet · \(skipped) beibehalten · \(unresolved) offen · \(failures) Fehler"
                : "\(videos.count) Videos · Automatische TMDB-Zuordnung ausgeschaltet"
            status = summary
            lines.insert(summary, at: 0)
            if cleanup {
                status = "Cleanup Metadaten · Verwaiste Einträge prüfen …"
                do {
                    let report = try await client.cleanupMetadata(livePaths: Set(found.map(\.path))) { [weak self] message in
                        await self?.updateCleanupProgress(message)
                    }
                    cleanupReport = report
                    artworkCache.removeAllObjects()
                    status = report
                    lines.append(report)
                } catch {
                    // The complete catalog was already saved. Never roll it back for a cleanup error.
                    let message = "Cleanup nicht abgeschlossen: \(error.localizedDescription). Bereits gelöschte Dateien bleiben entfernt; der Katalog ist aktualisiert."
                    cleanupReport += "\n" + message
                    status = message; lines.append(cleanupReport)
                    self.error = message; service = nil; connected = false
                }
            }
        } catch {
            videos = previous
            lines.insert("Abgleich nicht abgeschlossen: \(error.localizedDescription)", at: 0)
            if error is CancellationError { status = "Abgleich abgebrochen · Vorheriger Katalog beibehalten" }
            else { self.error = error.localizedDescription; service = nil; connected = false; status = "Abgleich fehlgeschlagen · Vorheriger Katalog beibehalten" }
            if cleanup { cleanupReport = "Cleanup nicht ausgeführt: Scan unvollständig. Keine Metadaten gelöscht.\n" + error.localizedDescription }
        }
    }
    private func updateCleanupProgress(_ message: String) {
        cleanupReport = message; status = message
    }
    private func discovered(_ video: Video, previous: Video?) {
        scanFoundCount += 1
        status = "NAS durchsuchen · \(scanFoundCount) Videos gefunden …"
        guard !videos.contains(where: { $0.id == video.id }) else { return }
        videos.append(previous ?? video); if selected == nil { selected = video.id }
    }
    func imageURL(_ remote: String) -> URL { Catalog.base.appendingPathComponent("image-" + stableKey(settings.identity + remote) + ".jpg") }
    func image(for video: Video) -> UIImage? {
        guard let path = video.record?.imageFile else { return nil }
        let url = imageURL(path)
        let key = url.path as NSString
        if let cached = artworkCache.object(forKey: key) { return cached }
        guard let image = Artwork.image(url: url) else { return nil }
        let cost = image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0
        artworkCache.setObject(image, forKey: key, cost: cost)
        return image
    }
    private func cacheImage(_ data: Data, record: FilmRecord) throws {
        guard let remote = record.imageFile else { return }
        try FileManager.default.createDirectory(at: Catalog.base, withIntermediateDirectories: true)
        try data.write(to: imageURL(remote), options: .atomic)
        artworkCache.removeObject(forKey: imageURL(remote).path as NSString)
    }
    static func fetchImage(_ path: String?) async throws -> Data? {
        guard let path else { return nil }; let data = try await TMDB.image(path)
        guard let image = Artwork.image(data: data), let jpg = image.jpegData(compressionQuality: 0.9) else { throw AppError.message("Bildformat kann nicht gelesen werden.") }
        return jpg
    }
    /// An editor must begin with authoritative NAS metadata, not a potentially
    /// stale gallery cache left behind by another device or an interrupted scan.
    func editorSnapshot(_ video: Video) async throws -> Video {
        guard !busy else { throw AppError.message("Bitte den laufenden Vorgang beenden.") }
        busy = true
        defer { busy = false }
        await pauseFolderWork()
        defer { startFolderMetadata() }
        let client = try await connection()
        var snapshot = video
        if try await client.hasMetadataRoot() {
            snapshot.record = try await client.loadRecord(video.path)
        } else { snapshot.record = nil }
        try Task.checkCancellation()
        return snapshot
    }
    func save(video: Video, manual: FilmInfo?, online: FilmInfo?, tmdbID: Int?, image: Data?, source: String?, tmdbEpisode: EpisodeReference? = nil) async -> Bool {
        guard !busy else { error = "Bitte den laufenden Vorgang beenden."; return false }
        busy = true; defer { busy = false }
        await pauseFolderWork()
        defer { startFolderMetadata() }
        var saved = false
        do {
            let client = try await connection()
            let metadataExists = try await client.hasMetadataRoot()
            let latest: FilmRecord?
            if metadataExists { latest = try await client.loadRecord(video.path) } else { latest = nil }
            guard FilmRecord.sameRevision(latest, video.record) else {
                throw AppError.message("Die Filminformationen wurden seit dem Öffnen dieses Editors auf dem NAS geändert. Deine Eingaben wurden nicht überschrieben. Bitte den Dialog schließen und erneut öffnen, um den aktuellen Stand zu laden.")
            }
            var record = video.record ?? FilmRecord(library: settings.identity, path: video.path)
            record.manual = manual; record.online = online; record.tmdbID = tmdbID; record.tmdbEpisode = tmdbEpisode
            if image != nil { record.imageSource = source }
            record = try await client.saveRecord(record, image: image); saved = true
            if let index = videos.firstIndex(where: { $0.id == video.id }) { videos[index].record = record }
            if let image { try cacheImage(image, record: record) }
            imageRevision += 1
            try await catalog?.save(videos, library: settings.identity)
            status = "Filminformationen auf dem NAS gespeichert"; return true
        } catch {
            self.error = saved ? "Auf dem NAS gespeichert. Lokale Anzeige bitte über Abgleichen erneuern: \(error.localizedDescription)" : error.localizedDescription
            return saved
        }
    }
    func play(_ video: Video) async {
        guard !busy, playback == nil else { return }
        busy = true
        defer { busy = false }
        do {
            status = "SMB-Streaming vorbereiten …"
            let client = try await connection()
            try await client.validatePreview(video)
            try Task.checkCancellation()
            let choice = PlaybackChoice.saved(UserDefaults.standard.string(forKey: PlaybackChoice.defaultsKey))
            playback = PlaybackSession(video: videos.first(where: { $0.id == video.id }) ?? video, client: client, choice: choice)
            status = "SMB-Streaming · Player: \(choice.label)"
        } catch {
            self.error = error.localizedDescription
            status = "Wiedergabe nicht möglich"
        }
    }
    func inspectAudio(asset: AVAsset, video: Video) async {
        var lines = ["Tonprüfung: " + video.path]
        do {
            let tracks = try await asset.loadTracks(withMediaType: .audio)
            lines.append("Erkannte Tonspuren: \(tracks.count)")
            if tracks.isEmpty { lines.append("AVFoundation erkennt keine Tonspur. Das kann an der Datei oder am Containerformat liegen.") }
            for (index, track) in tracks.enumerated() {
                let playable = try await track.load(.isPlayable)
                let enabled = try await track.load(.isEnabled)
                let formats = try await track.load(.formatDescriptions)
                let codecs = formats.map { description -> String in
                    let code = CMFormatDescriptionGetMediaSubType(description)
                    let bytes = [24, 16, 8, 0].map { UInt8((code >> $0) & 255) }
                    return String(bytes: bytes, encoding: .ascii) ?? String(format: "0x%08X", code)
                }.joined(separator: ", ")
                lines.append("Spur \(index + 1): Codec \(codecs); laut AVFoundation abspielbar: \(playable ? "ja" : "nein"); in Datei aktiviert: \(enabled ? "ja" : "nein")")
            }
            lines.append("MP4/MOV sind Container; die enthaltenen Tonspuren können unterschiedliche Codecs haben. Abspielbarkeit ist keine Bestätigung der hörbaren Ausgabe über TV/Receiver. Bei mehreren Tonspuren im Player eine andere Spur probieren.")
        } catch { lines.append("Tonspurprüfung fehlgeschlagen: " + error.localizedDescription) }
        playbackReport = lines.joined(separator: "\n\n")
        print(playbackReport)
    }
    func previewClient(_ video: Video) async throws -> NASClient {
        guard !busy else { throw AppError.message("Bitte den laufenden Vorgang beenden.") }
        let client = try await connection()
        try await client.validatePreview(video)
        return client
    }
    func rememberPosition(_ seconds: Double, video: Video) async {
        guard seconds.isFinite, let index = videos.firstIndex(where: { $0.id == video.id }) else { return }
        videos[index].resume = max(0, seconds)
        do { try await catalog?.save(videos, library: settings.identity) } catch { self.error = error.localizedDescription }
    }
    func nasImage(_ path: String) async throws -> Data {
        guard !path.split(separator: "/").contains("..") else { throw AppError.message("Ungültiger Bildpfad.") }
        let client = try await connection(), raw = try await client.read(NASPath.join(path))
        guard let img = Artwork.image(data: raw), let jpeg = img.jpegData(compressionQuality: 0.9) else { throw AppError.message("Bitte eine lesbare JPEG- oder PNG-Datei wählen.") }
        return jpeg
    }
}
