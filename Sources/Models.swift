import Foundation

enum PlaybackChoice: String, CaseIterable, Identifiable {
    case automatic, apple, ffmpeg
    static let defaultsKey = "playbackEngine"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .automatic: return "Automatisch"
        case .apple: return "Apple"
        case .ffmpeg: return "FFmpeg"
        }
    }
    static func saved(_ raw: String?) -> PlaybackChoice { PlaybackChoice(rawValue: raw ?? "") ?? .automatic }
    func firstEngine(path: String) -> PlaybackChoice {
        guard self == .automatic else { return self }
        return ["mp4", "m4v", "mov"].contains((path as NSString).pathExtension.lowercased()) ? .apple : .ffmpeg
    }
    func mayFallback(engine: PlaybackChoice, started: Bool) -> Bool {
        self == .automatic && engine == .apple && !started
    }
}

/// FFmpeg presentation timestamps may begin far from zero (e.g. MPEG-TS).
/// Editor positions and the 300-second limit are relative to the media start.
enum PreviewFrameTime {
    static func relative(presentation: Double, origin: Double) -> Double? {
        guard presentation.isFinite, origin.isFinite else { return nil }
        let value = presentation - origin
        return value.isFinite ? value : nil
    }
}

/// Read-thread-owned LRU cache, bounded by bytes rather than media duration.
struct PlaybackReadCache {
    let byteLimit: Int
    private(set) var byteCount = 0
    private var entries: [Int64: Data] = [:]
    private var order: [Int64] = []
    init(byteLimit: Int) { self.byteLimit = max(0, byteLimit) }
    mutating func data(at offset: Int64) -> Data? {
        guard let data = entries[offset] else { return nil }
        order.removeAll { $0 == offset }; order.append(offset)
        return data
    }
    mutating func insert(_ data: Data, at offset: Int64) {
        guard !data.isEmpty, data.count <= byteLimit else { return }
        if let old = entries.removeValue(forKey: offset) { byteCount -= old.count }
        order.removeAll { $0 == offset }
        while byteCount > byteLimit - data.count, let oldest = order.first {
            order.removeFirst()
            if let old = entries.removeValue(forKey: oldest) { byteCount -= old.count }
        }
        entries[offset] = data; order.append(offset); byteCount += data.count
    }
}

enum PlaybackBytePosition {
    static func seek(current: Int64, size: Int64, offset: Int64, whence: Int32) -> Int64? {
        guard size >= 0 else { return nil }
        if whence & 0x10000 != 0 { return size } // AVSEEK_SIZE
        let base: Int64
        switch whence & ~Int32(0x20000) { // AVSEEK_FORCE does not change origin
        case 0: base = 0
        case 1: base = current
        case 2: base = size
        default: return nil
        }
        let (target, overflow) = base.addingReportingOverflow(offset)
        return !overflow && target >= 0 && target <= size ? target : nil
    }
}

struct NASSettings: Codable, Equatable {
    var host = ""
    var share = ""
    var root = ""
    var username = ""
    var domain = ""
    var metadataFolder = ".VideoAtNAS"
    var autoMetadata = false
    var identity: String { "\(host.lowercased())/\(share)/\(root)" }
    var isConfigured: Bool { !host.trimmingCharacters(in: .whitespaces).isEmpty && !share.isEmpty }
    func validate() throws {
        guard isConfigured, !host.contains(":"), !host.contains("/"), !share.contains("/") else {
            throw AppError.message("Bitte Hostname oder IPv4-Adresse ohne smb:// und einen Freigabenamen ohne Schrägstrich eingeben.")
        }
        for path in [root, metadataFolder] {
            guard !path.split(separator: "/").contains(".."), !path.contains("\\") else {
                throw AppError.message("Relative NAS-Pfade dürfen keine übergeordneten Verzeichnisse enthalten.")
            }
        }
        guard !metadataFolder.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")).isEmpty else {
            throw AppError.message("Bitte einen Verwaltungsordner angeben.")
        }
    }
}
struct FilmInfo: Codable, Equatable {
    var title: String
    var year = ""
    var genre = ""
    var overview = ""
}
struct FilmRecord: Codable, Equatable {
    var version = 1
    var library: String
    var path: String
    var online: FilmInfo?
    var manual: FilmInfo?
    var tmdbID: Int?
    var tmdbEpisode: EpisodeReference? = nil
    var imageFile: String?
    var imageSource: String?
    var modified = Date()
    // Optional for existing version-1 metadata. Each new commit gets a unique token.
    var revision: String? = nil
    func matchesRevision(_ other: FilmRecord) -> Bool {
        var left = self, right = other
        left.modified = Date(timeIntervalSince1970: 0)
        right.modified = left.modified
        guard left == right else { return false }
        if let revision { return revision == other.revision }
        // Legacy JSON records have no revision token. Permit only sub-microsecond
        // Date round-trip noise; every metadata field must still be identical.
        return abs(modified.timeIntervalSince(other.modified)) <= 0.000001
    }
    static func sameRevision(_ lhs: FilmRecord?, _ rhs: FilmRecord?) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil): return true
        case let (left?, right?): return left.matchesRevision(right)
        default: return false
        }
    }
    func displayed(fallback: String) -> FilmInfo { manual ?? online ?? FilmInfo(title: fallback) }
}
struct Video: Identifiable, Codable, Equatable {
    var id: String { path }
    var path: String
    var size: Int64
    var modified: Date
    var record: FilmRecord?
    var duration: Double?
    var resume: Double = 0
    // Optional for decoding catalogs created before Build 14. Recomputed per directory.
    var directoryNumbering: Bool? = nil
    var fallbackTitle: String {
        URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: ".", with: " ").replacingOccurrences(of: "_", with: " ")
    }
    var searchHint: FilmSearchHint { FilmSearchHint(path: path, directoryNumbering: directoryNumbering == true) }
    var info: FilmInfo {
        guard let record else { return FilmInfo(title: searchHint.displayTitle, year: searchHint.year) }
        var result = record.displayed(fallback: searchHint.title)
        if result.year.isEmpty {
            result.year = FilmTitle.yearPrefix(result.title)?.year ?? FilmTitle.yearPrefix(fallbackTitle)?.year ?? ""
        }
        return result
    }
    var displayTitle: String {
        // Parsed fallback titles are already clean; keep numeric words in the title.
        guard record != nil else { return info.title }
        let title = info.title
        if directoryNumbering == true,
           let number = DirectoryTitles.prefixNumber(URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent),
           DirectoryTitles.prefixNumber(title) == number {
            return DirectoryTitles.removingPrefix(title)
        }
        return FilmTitle.displayTitle(title)
    }
    var parent: String { (path as NSString).deletingLastPathComponent }
    var durationLabel: String {
        guard let duration, duration.isFinite else { return "Laufzeit noch nicht gelesen" }
        return "\(Int(duration) / 3600) Std. \(Int(duration) % 3600 / 60) Min."
    }
}
enum AppError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let text) = self { return text }; return nil }
}
enum NASPath {
    static func join(_ parts: String...) -> String { parts.flatMap { $0.split(separator: "/") }.joined(separator: "/") }
    static let videoExtensions: Set<String> = ["mp4", "m4v", "mov", "mkv", "avi", "mpg", "mpeg", "ts", "m2ts", "wmv", "webm"]
}

/// Only paths covered by the normal recursive video scan can become cleanup candidates.
enum MetadataCleanupPolicy {
    static func covers(_ path: String, settings: NASSettings, directFolder: String? = nil) -> Bool {
        if let directFolder, (path as NSString).deletingLastPathComponent != directFolder { return false }
        guard !path.isEmpty, !path.hasPrefix("/"), !path.contains("\\"),
              NASPath.join(path) == path else { return false }
        let components = path.split(separator: "/")
        guard !components.contains(where: { $0 == "." || $0 == ".." || $0.hasPrefix(".") }),
              NASPath.videoExtensions.contains((path as NSString).pathExtension.lowercased()) else { return false }
        let root = NASPath.join(settings.root)
        let metadata = NASPath.join(settings.metadataFolder)
        return (root.isEmpty || path.hasPrefix(root + "/"))
            && path != metadata && !path.hasPrefix(metadata + "/")
    }
}

enum PreviewBounds {
    /// Clamp an AVFoundation byte request without integer overflow.
    static func bytes(offset: Int64, requestedOffset: Int64, length: Int, toEnd: Bool, size: Int64) throws -> Range<Int64> {
        guard size > 0, requestedOffset >= 0, requestedOffset <= size,
              offset >= requestedOffset, offset <= size, length >= 0 else {
            throw AppError.message("Ungültiger Vorschau-Lesebereich.")
        }
        let remaining = size - requestedOffset
        let end = toEnd ? size : requestedOffset + min(remaining, Int64(length))
        guard offset <= end else { throw AppError.message("Vorschau-Leseposition liegt außerhalb der Anfrage.") }
        return offset..<end
    }
}


/// Evaluate only video siblings in the same immediate directory, never descendants.
enum DirectoryTitles {
    private static let pattern = #"^\s*(\d{2})(?:\s*[-–—]\s*|\s+)(?=\S)"#
    static func prefixNumber(_ value: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)),
              let range = Range(match.range(at: 1), in: value) else { return nil }
        return String(value[range])
    }
    static func removingPrefix(_ value: String) -> String {
        value.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
    }
    static func applying(to videos: [Video]) -> [Video] {
        let groups = Dictionary(grouping: videos, by: \.parent)
        let numbered = Set(groups.compactMap { parent, siblings -> String? in
            let count = siblings.filter {
                prefixNumber(URL(fileURLWithPath: $0.path).deletingPathExtension().lastPathComponent) != nil
            }.count
            return siblings.count >= 2 && count > siblings.count / 2 ? parent : nil
        })
        return videos.map { video in
            var result = video
            result.directoryNumbering = numbered.contains(video.parent)
            return result
        }
    }
}

/// Query-only cleanup. Original filenames and saved metadata remain untouched.
enum TMDBSearchText {
    static func cleaned(_ value: String) -> String {
        var result = ""
        let hidden = CharacterSet(charactersIn: "\u{00AD}\u{200B}\u{200E}\u{200F}\u{202A}\u{202B}\u{202C}\u{202D}\u{202E}\u{2060}\u{2066}\u{2067}\u{2068}\u{2069}\u{FEFF}")
        for scalar in value.precomposedStringWithCanonicalMapping.unicodeScalars {
            if hidden.contains(scalar) { continue }
            if CharacterSet.whitespacesAndNewlines.contains(scalar) || CharacterSet.controlCharacters.contains(scalar) {
                result.append(" ")
            } else { result.unicodeScalars.append(scalar) }
        }
        return result.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ").precomposedStringWithCanonicalMapping
    }
    static func queries(_ value: String) -> [String] {
        let original = cleaned(value)
        guard !original.isEmpty else { return [] }
        var ascii = original
        for (from, to) in [("Ä", "Ae"), ("Ö", "Oe"), ("Ü", "Ue"), ("ä", "ae"), ("ö", "oe"), ("ü", "ue"), ("ß", "ss"), ("ẞ", "SS")] {
            ascii = ascii.replacingOccurrences(of: from, with: to)
        }
        return ascii == original ? [original] : [original, ascii]
    }
}

/// Stable TV coordinates; tmdbID stores the series ID, never a movie ID.
struct EpisodeReference: Codable, Equatable {
    let season: Int
    let episode: Int
    var label: String { String(format: "S%02dE%02d", season, episode) }
}
struct EpisodeHint {
    let reference: EpisodeReference
    let title: String
    let folderConflict: Bool
}

/// A search suggestion only. Ambiguous online results always require confirmation.
struct FilmSearchHint {
    let title: String
    let year: String
    let origin: String
    var episode: EpisodeHint? = nil
    init(path: String, directoryNumbering: Bool = false) {
        let file = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        // Parse episode coordinates before any numeric-prefix cleanup.
        let parentsForEpisode = (path as NSString).deletingLastPathComponent.split(separator: "/").reversed().map(String.init)
        let pattern = #"(?i)^\s*s(\d{1,2})\s*[-–—]?\s*e(\d{1,3})(?=$|[\s._–—-])\s*[-–—._ ]*"#
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: file, range: NSRange(file.startIndex..., in: file)),
           let sr = Range(match.range(at: 1), in: file), let er = Range(match.range(at: 2), in: file),
           let whole = Range(match.range, in: file), let season = Int(file[sr]), let number = Int(file[er]), number > 0 {
            var folderSeason: Int?
            var series: (title: String, year: String)?
            var seriesFolder = ""
            for folder in parentsForEpisode {
                let clean = TMDBSearchText.cleaned(folder)
                if let seasonRegex = try? NSRegularExpression(pattern: #"(?i)^(?:s|staffel|season)\s*[-_ ]?\s*(\d{1,2})$"#),
                   let found = seasonRegex.firstMatch(in: clean, range: NSRange(clean.startIndex..., in: clean)),
                   let range = Range(found.range(at: 1), in: clean) {
                    if folderSeason == nil { folderSeason = Int(clean[range]) }
                    continue
                }
                let parsed = Self.parse(folder)
                if !Self.generic(parsed.title) { series = parsed; seriesFolder = folder; break }
            }
            // Never interpret an episode filename as a movie when its series is unknown.
            let parsedEpisode = Self.parse(String(file[whole.upperBound...]))
            title = series?.title ?? ""
            year = series?.year ?? ""
            origin = seriesFolder.isEmpty ? file : seriesFolder
            episode = EpisodeHint(reference: EpisodeReference(season: season, episode: number),
                                  title: parsedEpisode.title, folderConflict: folderSeason.map { $0 != season } ?? false)
            return
        }
        let own = Self.parse(directoryNumbering ? DirectoryTitles.removingPrefix(file) : file)
        let parents = (path as NSString).deletingLastPathComponent.split(separator: "/").reversed().map(String.init)
        if Self.generic(own.title) {
            for folder in parents {
                let candidate = Self.parse(folder)
                if !Self.generic(candidate.title) {
                    title = candidate.title; year = candidate.year; origin = folder
                    return
                }
            }
        }
        let context = parents.map { Self.parse($0) }.first { !Self.generic($0.title) }
        title = own.title.isEmpty ? file : own.title
        if own.year.isEmpty, let context, FilmTitle.normalized(context.title) == FilmTitle.normalized(own.title) {
            year = context.year
        } else { year = own.year }
        origin = URL(fileURLWithPath: path).lastPathComponent
        parentTitle = context?.title
    }
    var displayTitle: String {
        guard let episode else { return title }
        return [title, episode.reference.label, episode.title].filter { !$0.isEmpty }.joined(separator: " – ")
    }
    var queries: [String] {
        var result = [title]
        // Combine the nearest informative parent with a descriptive filename.
        // Never use a collection name alone to identify one of its films.
        if let context = parentTitle, FilmTitle.normalized(context) != FilmTitle.normalized(title) {
            result.insert(context + " " + title, at: 0)
        }
        // Submit both common ASCII umlaut spelling and its German variant.
        let variants = result.map { value -> String in
            var text = value
            for (from, to) in [("ae", "ä"), ("oe", "ö"), ("ue", "ü")] {
                text = text.replacingOccurrences(of: from, with: to, options: .caseInsensitive)
            }
            return text
        }
        for variant in variants where !result.contains(variant) { result.append(variant) }
        return result
    }
    private var parentTitle: String? = nil
    private static func parse(_ raw: String) -> (title: String, year: String) {
        let prefixed = FilmTitle.yearPrefix(raw)
        var text = FilmTitle.displayTitle(prefixed?.title ?? raw).replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: ".", with: " ")
        text = FilmTitle.displayTitle(text)
        text = text.replacingOccurrences(of: #"^\s*\d{1,3}\s*[-–—]\s*"#, with: "", options: .regularExpression)
        var year = prefixed?.year ?? ""
        // Require a title before the year; films titled 1917 or 2001 retain their title.
        let pattern = #"\s+[\(\[]?((?:19|20)\d{2})(?:[\)\]]|\b)"#
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let value = Range(match.range(at: 1), in: text), let cut = Range(match.range, in: text) {
            if year.isEmpty { year = String(text[value]) }
            text = String(text[..<cut.lowerBound])
        }
        text = text.replacingOccurrences(of: #"(?i)\s+(?:2160p|1080p|720p|480p|4k|bluray|brrip|webrip|web-dl|hdtv|x264|x265|h264|h265|hevc)\b.*$"#, with: "", options: .regularExpression)
        // A year/codec cut can leave an open language group, e.g. "Brothers (ger".
        // Only treat delimited language codes as technical suffixes: retain titles
        // such as "The Good German" and words such as "Germinal" in parentheses.
        text = text.replacingOccurrences(of: #"(?i)\s*[\(\[]\s*(?:ger|deu|german|deutsch|eng|english|en|de|multi|dual)(?=$|[\s\)\]\(\[,;+/-]).*$"#, with: "", options: .regularExpression)
        // Remove a dangling opening delimiter left by a technical/year cut,
        // while preserving complete title parentheses such as "(Director's Cut)".
        text = text.replacingOccurrences(of: #"\s*[\(\[]\s*$"#, with: "", options: .regularExpression)
        text = text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "-–—")))
        return (text, year)
    }
    private static func generic(_ title: String) -> Bool {
        let value = title.lowercased()
        let folders: Set<String> = ["", "filme", "film", "movies", "movie", "videos", "video", "archiv", "archive", "1080p", "720p", "2160p", "480p", "4k", "uhd", "hd", "sd", "bluray", "bdrip", "webrip", "web-dl", "h264", "h265", "x264", "x265", "hevc", "video ts", "bdmv", "stream"]
        return folders.contains(value) || value.range(of: #"^(?:(?:video|movie|film|clip|part|cd|disc|dvd)\s*[- ]?\s*)?\d+$"#, options: .regularExpression) != nil
    }
}


/// Exact comparison after harmless spelling/punctuation normalization.
/// Deliberately avoids fuzzy matching and substring acceptance.
enum FilmTitle {
    /// Four digits followed by a spaced dash denote a release-year prefix.
    /// A bare numeric title (1917) or 2001 A Space Odyssey remains intact.
    static func yearPrefix(_ value: String) -> (title: String, year: String)? {
        let pattern = #"^\s*(\d{4})\s+[-–—]\s+(.+?)\s*$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)),
              let yearRange = Range(match.range(at: 1), in: value),
              let titleRange = Range(match.range(at: 2), in: value) else { return nil }
        return (String(value[titleRange]), String(value[yearRange]))
    }
    /// Remove explicit catalog numbering, while retaining numeric movie titles.
    /// This is presentation only; manual and online metadata stay unchanged.
    static func displayTitle(_ value: String) -> String {
        let cleaned = (yearPrefix(value)?.title ?? value).replacingOccurrences(
            of: #"^\s*(?:\(\d{1,2}\)\s*|\d{1,3}\s*[-–—_]\s*|\d{1,3}\.\s+|0\d\s+)"#,
            with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? value : cleaned
    }
    static func normalized(_ value: String) -> String {
        var text = TMDBSearchText.cleaned(value).lowercased()
        for (from, to) in [("ä", "ae"), ("ö", "oe"), ("ü", "ue"), ("ß", "ss")] {
            text = text.replacingOccurrences(of: from, with: to)
        }
        text = text.folding(options: .diacriticInsensitive, locale: Locale(identifier: "de_DE"))
        return text.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: " ")
    }
    static func matches(_ title: String, year: String, hint: FilmSearchHint) -> Bool {
        (hint.year.isEmpty || hint.year == year) && hint.queries.contains { normalized($0) == normalized(title) }
    }
}
