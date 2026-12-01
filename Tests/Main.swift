import Foundation

@main
struct CoreTests {
    static func main() async throws {
        func check(_ condition: Bool, _ label: String) {
            guard condition else { fatalError("FAIL: \(label)") }
            print("PASS: \(label)")
        }
        var cleanupSettings = NASSettings()
        cleanupSettings.host = "nas"; cleanupSettings.share = "Videos"; cleanupSettings.root = "Filme"
        check(MetadataCleanupPolicy.covers("Filme/Serie/Staffel 1/S01E01.mkv", settings: cleanupSettings), "Cleanup covers nested videos in scanned root")
        for unsafe in ["Filme2/Alien.mkv", "Andere/Alien.mkv", "Filme/.hidden/Alien.mkv", "Filme/../Alien.mkv", "/Filme/Alien.mkv", "Filme//Alien.mkv", "Filme/cover.jpg", "Filme/link.txt", ""] {
            check(!MetadataCleanupPolicy.covers(unsafe, settings: cleanupSettings), "Cleanup preserves unscanned or unsafe path: " + unsafe)
        }
        check(MetadataCleanupPolicy.covers("Filme/Alien.mkv", settings: cleanupSettings, directFolder: "Filme"), "Direct cleanup includes selected folder")
        check(!MetadataCleanupPolicy.covers("Filme/Serie/Alien.mkv", settings: cleanupSettings, directFolder: "Filme"), "Direct cleanup excludes descendants")
        check(!MetadataCleanupPolicy.covers("Filme/Alien.mkv", settings: cleanupSettings, directFolder: "Filme2"), "Direct cleanup excludes sibling folders")
        cleanupSettings.metadataFolder = "Filme/Verwaltung"
        check(!MetadataCleanupPolicy.covers("Filme/Verwaltung/Alien.mkv", settings: cleanupSettings), "Cleanup never treats management directory as scanned video scope")
        cleanupSettings.root = ""
        check(MetadataCleanupPolicy.covers("Serien/Dark/S01E01.MKV", settings: cleanupSettings), "Cleanup supports share-root scans and uppercase video suffix")
        check(PreviewFrameTime.relative(presentation: 9012.32, origin: 9000).map { abs($0 - 12.32) < 0.000001 } == true, "TS frame PTS is converted to relative editor time")
        check(PreviewFrameTime.relative(presentation: 12.32, origin: 0) == 12.32, "Zero-origin MP4 keeps its timeline")
        check(PreviewFrameTime.relative(presentation: 10, origin: -2) == 12, "Negative media origin is normalized")
        check(PreviewFrameTime.relative(presentation: 9025, origin: 9000) == 25, "Relative time remains within preview despite large raw PTS")
        check(PreviewFrameTime.relative(presentation: .nan, origin: 0) == nil, "Invalid decoded frame timestamp is rejected")
        check(PreviewFrameTime.relative(presentation: 1, origin: .infinity) == nil, "Invalid media origin is rejected")
        var byteCache = PlaybackReadCache(byteLimit: 6)
        byteCache.insert(Data([1, 2]), at: 0)
        byteCache.insert(Data([3, 4]), at: 2)
        byteCache.insert(Data([5, 6]), at: 4)
        check(byteCache.byteCount == 6, "Byte cache respects capacity")
        check(byteCache.data(at: 0) == Data([1, 2]), "Byte cache reuses existing NAS blocks")
        byteCache.insert(Data([7, 8]), at: 6)
        check(byteCache.data(at: 2) == nil && byteCache.data(at: 0) != nil, "Byte cache evicts least recently used block")
        byteCache.insert(Data([9]), at: 0)
        check(byteCache.byteCount == 5 && byteCache.data(at: 0) == Data([9]), "Replacing cached block updates byte accounting")
        byteCache.insert(Data(repeating: 0, count: 7), at: 99)
        check(byteCache.byteCount == 5 && byteCache.data(at: 99) == nil, "Oversized cache item is rejected")
        var noCache = PlaybackReadCache(byteLimit: 0)
        noCache.insert(Data([1]), at: 0)
        check(noCache.byteCount == 0 && noCache.data(at: 0) == nil, "Movie playback does not enable preview cache")
        check(PlaybackChoice.saved(nil) == .automatic, "Existing installs default to automatic playback")
        check(PlaybackChoice.saved("invalid") == .automatic, "Unknown stored player choice has a safe default")
        check(PlaybackChoice.saved("ffmpeg") == .ffmpeg, "Stored FFmpeg selection survives reload")
        for ext in ["mp4", "M4V", "mov"] {
            check(PlaybackChoice.automatic.firstEngine(path: "Film." + ext) == .apple, "Automatic Apple-first choice: \(ext)")
        }
        for ext in ["mkv", "avi", "wmv", "webm", "ts"] {
            check(PlaybackChoice.automatic.firstEngine(path: "Film." + ext) == .ffmpeg, "Automatic FFmpeg choice: \(ext)")
        }
        check(PlaybackChoice.apple.firstEngine(path: "Film.mkv") == .apple, "Explicit Apple choice is respected for every file")
        check(PlaybackChoice.ffmpeg.firstEngine(path: "Film.mp4") == .ffmpeg, "Explicit FFmpeg choice is respected for every file")
        check(PlaybackChoice.automatic.mayFallback(engine: .apple, started: false), "Automatic start failure may fall back")
        check(!PlaybackChoice.automatic.mayFallback(engine: .apple, started: true), "Never change engines during a running film")
        check(!PlaybackChoice.apple.mayFallback(engine: .apple, started: false), "Explicit Apple never silently falls back")
        check(!PlaybackChoice.ffmpeg.mayFallback(engine: .ffmpeg, started: false), "Explicit FFmpeg never silently falls back")
        check(!PlaybackChoice.automatic.mayFallback(engine: .ffmpeg, started: false), "Fallback cannot form an engine loop")
        check(PlaybackBytePosition.seek(current: 90, size: 100, offset: 0, whence: 0x10000) == 100, "FFmpeg AVSEEK_SIZE returns file size")
        check(PlaybackBytePosition.seek(current: 10, size: 100, offset: 20, whence: 1) == 30, "FFmpeg relative forward seek")
        check(PlaybackBytePosition.seek(current: 90, size: 100, offset: -80, whence: 1) == 10, "FFmpeg relative backward seek")
        check(PlaybackBytePosition.seek(current: 90, size: 100, offset: -10, whence: 2) == 90, "FFmpeg seeks to an index near EOF")
        check(PlaybackBytePosition.seek(current: 0, size: 100, offset: 50, whence: 0x20000) == 50, "FFmpeg force flag retains seek origin")
        check(PlaybackBytePosition.seek(current: 0, size: 100, offset: -1, whence: 0) == nil, "Negative seek is rejected")
        check(PlaybackBytePosition.seek(current: 0, size: 100, offset: 101, whence: 0) == nil, "Seek past EOF is rejected")
        check(PlaybackBytePosition.seek(current: Int64.max - 1, size: Int64.max, offset: 10, whence: 1) == nil, "Byte seek rejects integer overflow")
        check(PlaybackBytePosition.seek(current: 0, size: 100, offset: 0, whence: 3) == nil, "Unknown seek origin is rejected")
        var baseRecord = FilmRecord(library: "test", path: "Movie.mkv")
        baseRecord.modified = Date(timeIntervalSinceReferenceDate: 812345678.1234567)
        baseRecord.online = FilmInfo(title: "Über den Wolken", year: "2024")
        let decodedRecord = try JSONDecoder().decode(FilmRecord.self, from: JSONEncoder().encode(baseRecord))
        check(FilmRecord.sameRevision(baseRecord, decodedRecord), "Legacy NAS JSON round-trip does not create an editor conflict")
        var roundedRecord = baseRecord
        roundedRecord.modified = baseRecord.modified.addingTimeInterval(0.0000005)
        check(FilmRecord.sameRevision(baseRecord, roundedRecord), "Sub-microsecond legacy timestamp noise is accepted")
        roundedRecord.online?.title = "Andere Zuordnung"
        check(!FilmRecord.sameRevision(baseRecord, roundedRecord), "Changed TMDB title is never treated as timestamp noise")
        var committed = baseRecord; committed.revision = "revision-a"
        var reloaded = committed; reloaded.modified = committed.modified.addingTimeInterval(0.0000005)
        check(FilmRecord.sameRevision(committed, reloaded), "Revision token survives timestamp conversion")
        reloaded.revision = "revision-b"
        check(!FilmRecord.sameRevision(committed, reloaded), "External commit conflicts even with identical film fields")
        check(!FilmRecord.sameRevision(baseRecord, committed), "Legacy/new revision mismatch remains a conflict")
        check(FilmRecord.sameRevision(nil, nil), "New metadata may be saved")
        check(!FilmRecord.sameRevision(nil, committed), "Concurrent creation remains a conflict")
        check(!FilmRecord.sameRevision(committed, nil), "Concurrent deletion remains a conflict")
        var laterLegacy = baseRecord; laterLegacy.modified = baseRecord.modified.addingTimeInterval(1)
        check(!FilmRecord.sameRevision(baseRecord, laterLegacy), "Actual legacy timestamp change remains a conflict")
        let dune = FilmSearchHint(path: "Filme/Dune (2021)/video_01.mkv")
        check(try PreviewBounds.bytes(offset: 20, requestedOffset: 10, length: 30, toEnd: false, size: 100) == 20..<40, "Preview resumes a partial request")
        check(try PreviewBounds.bytes(offset: 90, requestedOffset: 90, length: 100, toEnd: false, size: 100) == 90..<100, "Preview clamps at EOF")
        check(try PreviewBounds.bytes(offset: 0, requestedOffset: 0, length: 2, toEnd: true, size: 100) == 0..<100, "AVFoundation all-to-end requests retain file length")
        check(try PreviewBounds.bytes(offset: Int64.max - 2, requestedOffset: Int64.max - 2, length: Int.max, toEnd: false, size: Int64.max) == (Int64.max - 2)..<Int64.max, "Preview request does not overflow")
        do {
            _ = try PreviewBounds.bytes(offset: -1, requestedOffset: -1, length: 1, toEnd: false, size: 100)
            fatalError("Accepted negative preview offset")
        } catch { print("PASS: invalid preview range rejected") }
        for (raw, expected) in [
            ("(01) Alien", "Alien"), ("02 - Arrival", "Arrival"),
            ("03_Constantine", "Constantine"), ("04. Brothers", "Brothers"),
            ("02 X-Men II", "X-Men II"), ("03 Sir Quickly Und Die Frauen", "Sir Quickly Und Die Frauen"),
            ("02 Connect four - Ihr Kinderlein kommet", "Connect four - Ihr Kinderlein kommet"),
            ("02 Die Lange Nacht", "Die Lange Nacht"), ("00 Ad Astra", "Ad Astra"),
            ("1917", "1917"), ("2001 A Space Odyssey", "2001 A Space Odyssey"),
            ("12 Monkeys", "12 Monkeys"), ("(500) Days of Summer", "(500) Days of Summer"),
            ("(01)", "(01)")
        ] {
            check(FilmTitle.displayTitle(raw) == expected, "Display numbering: \(raw)")
        }
        check(FilmSearchHint(path: "Filme/(02) Arrival.2016.mkv").title == "Arrival", "Parenthesized catalog number removed before search")
        for filename in ["02 X-Men II (2003).mp4", "02.X-Men.II.2003.mp4", "02_X-Men_II_2003.mp4"] {
            let hint = FilmSearchHint(path: "Filme/" + filename)
            check(hint.title == "X-Men II" && hint.year == "2003", "Numbering cleaned before TMDB search: \(filename)")
            check(hint.queries.contains("X-Men II"), "TMDB receives cleaned title")
        }
        for (path, title, year) in [
            ("1979 - Alien (eng).mkv", "Alien", "1979"),
            ("2021 - Dune.mp4", "Dune", "2021"),
            ("2021 - Dune (de) 1984.mp4", "Dune", "2021"),
            ("1968 - 2001 A Space Odyssey.mp4", "2001 A Space Odyssey", "1968")
        ] {
            let hint = FilmSearchHint(path: path)
            let video = Video(path: path, size: 1, modified: Date())
            check(hint.title == title && hint.year == year, "Year prefix for search: \(path)")
            check(video.displayTitle == title && video.info.year == year, "Year prefix for gallery: \(path)")
        }
        let yearParent = FilmSearchHint(path: "Filme/1979 - Alien/movie.mp4")
        check(yearParent.title == "Alien" && yearParent.year == "1979", "Year prefix from informative parent")
        var yearCached = Video(path: "1979 - Alien.mkv", size: 1, modified: Date())
        yearCached.record = FilmRecord(library: "test", path: yearCached.path, manual: FilmInfo(title: "1979 - Alien"))
        check(yearCached.displayTitle == "Alien" && yearCached.info.year == "1979", "Cached prefix cleaned and year filled")
        check(yearCached.record?.manual?.title == "1979 - Alien", "Cached original metadata preserved")
        yearCached.record?.manual?.year = "1980"
        check(yearCached.info.year == "1980", "Explicit manual year takes precedence")
        check(FilmTitle.displayTitle("2021 - Dune") == "Dune", "Stored title year prefix removed")
        let siblingPaths = [
            "Reihe/11 - Arrival (de) 2016.mkv",
            "Reihe/12 X-Men II (eng) 2003.mp4",
            "Reihe/13 - Brothers (de) 2024.mov",
            "Reihe/Unnummeriert (eng) 2020.mp4",
            "Andere/12 Monkeys (eng) 1995.mkv",
            "Andere/Arrival (de) 2016.mkv",
            "Reihe/Unterordner/12 Monkeys (de) 1995.mkv"
        ]
        let siblings = DirectoryTitles.applying(to: siblingPaths.map { Video(path: $0, size: 1, modified: Date()) })
        check(siblings[0].displayTitle == "Arrival" && siblings[0].info.year == "2016", "Number, language and release year separated")
        check(siblings[1].displayTitle == "X-Men II" && siblings[1].searchHint.title == "X-Men II", "Majority strips non-zero-padded whitespace prefixes for display and search")
        check(siblings[2].displayTitle == "Brothers", "Mixed dash/space numbering contributes to same majority")
        check(siblings[3].displayTitle == "Unnummeriert", "Unnumbered sibling is retained with clean suffix")
        check(siblings[4].displayTitle == "12 Monkeys", "Tie in separate directory preserves numeric title")
        check(siblings[6].displayTitle == "12 Monkeys", "Descendants do not inherit parent numbering")
        var storedSibling = siblings[1]
        storedSibling.record = FilmRecord(library: "test", path: storedSibling.path, manual: FilmInfo(title: "12 X-Men II"))
        let before = storedSibling.record
        check(storedSibling.displayTitle == "X-Men II" && storedSibling.record == before, "Cached prefixed title is cleaned without changing saved metadata")
        storedSibling.record?.manual?.title = "12 Monkeys"
        storedSibling.path = "Reihe/13 - A.mkv"
        check(storedSibling.displayTitle == "12 Monkeys", "Different numeric manual title is retained")
        let oldCatalog = #"{"path":"Alt/Film.mp4","size":1,"modified":0,"resume":0}"#
        let oldVideo = try JSONDecoder().decode(Video.self, from: Data(oldCatalog.utf8))
        check(oldVideo.directoryNumbering == nil, "Pre-Build14 catalogs remain decodable")
        check(DirectoryTitles.applying(to: [siblings[1]])[0].directoryNumbering == false, "Majority is recomputed when directory contents change")
        let numberedParent = FilmSearchHint(path: "Filme/02 X-Men II (2003)/movie.mp4")
        check(numberedParent.title == "X-Men II" && numberedParent.year == "2003", "Parent-directory numbering cleaned")
        var cachedNumbered = Video(path: "02 X-Men II (2003).mp4", size: 1, modified: Date())
        cachedNumbered.record = FilmRecord(library: "test", path: cachedNumbered.path, manual: FilmInfo(title: "02 X-Men II"))
        check(cachedNumbered.displayTitle == "X-Men II", "Cached record display is cleaned without rescan")
        check(cachedNumbered.record?.manual?.title == "02 X-Men II", "Saved metadata remains untouched")
        let languageCases: [(String, String, String)] = [
            ("Brothers_(ger_2024).mkv", "Brothers", "2024"),
            ("Bridge_of_Spies_(ger_2015).mkv", "Bridge of Spies", "2015"),
            ("Constantine_(ger)_2005.mp4", "Constantine", "2005"),
            ("Brothers_(GER).mkv", "Brothers", ""),
            ("Brothers_[deu_eng]_2024_1080p.mkv", "Brothers", "2024"),
            ("Brothers_(german_ac3)_2024.mkv", "Brothers", "2024"),
            ("Brothers_(ger_1080p).mkv", "Brothers", ""),
            ("Brothers_(ger.mkv", "Brothers", ""),
            ("The_Good_German_2006.mkv", "The Good German", "2006"),
            ("Film_(Germinal)_2024.mkv", "Film (Germinal)", "2024"),
            ("Film_(Director's_Cut)_2024.mkv", "Film (Director's Cut)", "2024")
        ]
        for (path, title, year) in languageCases {
            let hint = FilmSearchHint(path: path)
            check(hint.title == title && hint.year == year, "Language suffix/title preservation: \(path)")
        }
        let languageParent = FilmSearchHint(path: "Filme/Brothers_(ger_2024)/movie.mkv")
        check(languageParent.title == "Brothers" && languageParent.year == "2024", "Parent-directory language suffix removed with year retained")
        let languageVideo = Video(path: "Brothers_(ger_2024).mkv", size: 0, modified: Date())
        check(languageVideo.info.title == "Brothers", "Tile fallback uses cleaned title without a rescan")
        var customVideo = languageVideo
        var customRecord = FilmRecord(library: "test", path: customVideo.path)
        customRecord.manual = FilmInfo(title: "Eigener Titel (ger)")
        customVideo.record = customRecord
        check(customVideo.info.title == "Eigener Titel (ger)", "Manual titles remain unchanged")
        check(dune.title == "Dune" && dune.year == "2021", "Generic filename uses parent title and year")
        let alien = FilmSearchHint(path: "Filme/Alien (1979)/1080p/movie.mp4")
        check(alien.title == "Alien" && alien.year == "1979", "Technical parent directory is skipped")
        let named = FilmSearchHint(path: "Filme/Falscher Ordner/Arrival.2016.1080p.mkv")
        check(named.title == "Arrival" && named.year == "2016", "Descriptive filename takes priority over parent")
        check(FilmSearchHint(path: "Filme/1917.mp4").title == "1917", "Numeric film title remains intact without informative parent")
        check(FilmSearchHint(path: "Filme/2001 A Space Odyssey.mp4").title == "2001 A Space Odyssey", "Leading title year retained")
        let towers = FilmSearchHint(path: "Filme/Der Herr der Ringe/02 - die zwei Tuerme.mkv")
        check(towers.queries.contains("Der Herr der Ringe die zwei Türme"), "Search submits German umlaut variant as well")
        check(FilmSearchHint(path: "Filme/Dune (2021)/Dune.mkv").year == "2021", "Matching parent title contributes release year")
        check(towers.title == "die zwei Tuerme", "Leading sequence number removed")
        check(towers.queries.contains("Der Herr der Ringe die zwei Tuerme"), "Collection folder supplements descriptive filename")
        check(FilmTitle.matches("Der Herr der Ringe: Die zwei Türme", year: "2002", hint: towers), "Umlaut spelling and contextual title match")
        check(!FilmTitle.matches("Der Herr der Ringe: Die Rückkehr des Königs", year: "2003", hint: towers), "Different film in same collection rejected")
        check(!FilmTitle.matches("Dune", year: "1984", hint: dune), "Remake with wrong year rejected")
        let alienHint = FilmSearchHint(path: "Alien (1979).mp4")
        let titles = [("Alien", "1979"), ("Aliens", "1986"), ("Alien Covenant", "2017")]
        check(titles.filter { FilmTitle.matches($0.0, year: $0.1, hint: alienHint) }.count == 1, "Unrelated search results do not block the one matching film")
        let remake = FilmSearchHint(path: "Dune.mp4")
        check(["1984", "2021"].filter { FilmTitle.matches("Dune", year: $0, hint: remake) }.count == 2, "Ambiguous remakes remain unresolved without year")
        var settings = NASSettings(); settings.host = "nas.local"; settings.share = "Videos"; settings.root = "Filme/Archiv"
        try settings.validate()
        check(NASPath.join("/Filme/", "/Urlaub/", "2026") == "Filme/Urlaub/2026", "NAS path normalization")
        var unsafe = settings; unsafe.root = "Filme/../Privat"
        do { try unsafe.validate(); fatalError("Accepted traversal") } catch { print("PASS: traversal rejected") }
        check(stableKey("Filme/A.mov") != stableKey("Filme/B.mov"), "Stable, distinct record keys")
        check(stableKey("test") == "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08", "SHA-256 key")
        let online = FilmInfo(title: "Online", year: "2024", genre: "Drama", overview: "Onlinebeschreibung")
        let manual = FilmInfo(title: "Eigener Titel", year: "2025", genre: "Urlaub", overview: "Eigene Beschreibung")
        let record = FilmRecord(library: settings.identity, path: "Filme/A.mp4", online: online, manual: manual, tmdbID: 42)
        check(record.displayed(fallback: "Dateiname") == manual, "Manual values take precedence")
        let roundtrip = try JSONDecoder().decode(FilmRecord.self, from: JSONEncoder().encode(record))
        check(roundtrip == record, "Lossless NAS metadata round trip")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let catalog = try Catalog(url: folder.appendingPathComponent("test.sqlite"))
        let video = Video(path: "Filme/A.mp4", size: 123, modified: Date(timeIntervalSince1970: 123456), record: record, duration: 5400, resume: 127)
        try await catalog.save([video], library: settings.identity)
        let loaded = try await catalog.load(settings.identity)
        check(loaded == [video], "SQLite persists metadata, file fingerprint and playback position")
        let other = try await catalog.load("different-nas")
        check(other.isEmpty, "Libraries remain isolated")
        try await catalog.save([], library: "different-nas")
        let retained = try await catalog.load(settings.identity)
        check(retained == [video], "Updating another library preserves existing catalog")
        print("All core tests passed.")
    }
}
