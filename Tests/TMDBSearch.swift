import Foundation

/// Offline fixtures: no real token and no request to the live TMDB service.
private final class FixtureProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        if request.url!.path.contains("/search/tv") || request.url!.path.contains("/tv/") {
            let url = request.url!
            let json: String
            if url.path.contains("/search/tv") {
                let query = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!.first { $0.name == "query" }!.value!
                precondition(query == "Games of Thrones", "Search series folder, never episode title or Staffel 1")
                json = #"{"results":[{"id":1399,"name":"Game of Thrones","original_name":"Game of Thrones","first_air_date":"2011-04-17"},{"id":99,"name":"Games of Thrones","first_air_date":"2020-01-01"}],"total_pages":1}"#
            } else if url.path.contains("/tv/99/") {
                let response = HTTPURLResponse(url: url, statusCode: 404, httpVersion: nil, headerFields: nil)!
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Data("{}".utf8)); client?.urlProtocolDidFinishLoading(self); return
            } else if url.path.contains("/season/") {
                precondition(url.path.hasSuffix("/season/1/episode/1"), "Use parsed coordinates")
                json = #"{"name":"Der Winter naht","overview":"Episodenbeschreibung","air_date":"2011-04-17","still_path":"/episode.jpg","season_number":1,"episode_number":1}"#
            } else {
                precondition(url.path == "/3/tv/1399", "Series details, not movie details")
                json = #"{"name":"Game of Thrones","genres":[{"name":"Drama"}],"backdrop_path":"/series.jpg","poster_path":"/poster.jpg"}"#
            }
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(json.utf8)); client?.urlProtocolDidFinishLoading(self); return
        }
        let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!.queryItems!
        precondition(!items.contains { $0.name == "year" || $0.name == "primary_release_year" }, "Search must not send a year filter")
        let query = items.first { $0.name == "query" }!.value!
        precondition(["All is lost", "Über den Wolken", "Ueber den Wolken"].contains(query), "Only the cleaned title must be sent")
        precondition(Array(query.utf8) == Array(query.precomposedStringWithCanonicalMapping.utf8), "URL query must contain NFC Unicode")
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        let defaultData = Data(#"{"results":[{"id":1,"title":"All is lost","release_date":"2013-01-01"},{"id":2,"title":"All is lost","release_date":"2020-01-01"}],"total_pages":1}"#.utf8)
        let data: Data
        switch query {
        case "Über den Wolken": data = Data(#"{"results":[],"total_pages":1}"#.utf8)
        case "Ueber den Wolken": data = Data(#"{"results":[{"id":3,"title":"Über den Wolken","release_date":"2024-01-01"}],"total_pages":1}"#.utf8)
        default: data = defaultData
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@main
struct TMDBSearchTests {
    static func main() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FixtureProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let api = TMDB(token: "offline-fixture", session: session)
        let seriesHint = FilmSearchHint(path: "/Games of Thrones/Staffel 1/s01e01 - der Winter naht.mkv")
        precondition(seriesHint.title == "Games of Thrones" && seriesHint.episode?.title == "der Winter naht")
        precondition(seriesHint.episode?.reference == EpisodeReference(season: 1, episode: 1))
        precondition(seriesHint.episode?.folderConflict == false)
        let variants = ["/Games of Thrones/S01/S01-E01 - der Winter naht.mkv", "/Games of Thrones/S01 - E01 - der Winter naht.mkv"]
        for path in variants {
            let hint = FilmSearchHint(path: path)
            precondition(hint.title == seriesHint.title && hint.episode?.reference == seriesHint.episode?.reference)
        }
        let conflict = FilmSearchHint(path: "/Games of Thrones/Staffel 2/s01e01 - der Winter naht.mkv")
        precondition(conflict.episode?.folderConflict == true)
        if case .ambiguous = try await api.automaticMatch(conflict) {} else { fatalError("Conflicting folder prevents automatic assignment") }
        if case .found(let match) = try await api.automaticMatch(seriesHint) {
            precondition(match.id == 1399 && match.episode?.episode == 1, "Fuzzy series plus exact episode beats absent episode on exact-title rival")
            let details = try await api.details(match.id, episode: match.episode)
            precondition(details.title == "Game of Thrones – S01E01 – Der Winter naht")
            precondition(details.backdrop_path == "/episode.jpg" && details.info.year == "2011")
            var record = FilmRecord(library: "fixture", path: "episode.mkv")
            record.tmdbID = match.id; record.tmdbEpisode = match.episode; record.online = details.info
            let decoded = try JSONDecoder().decode(FilmRecord.self, from: JSONEncoder().encode(record))
            precondition(decoded == record, "Series coordinates survive NAS JSON roundtrip")
            let legacy = try JSONDecoder().decode(FilmRecord.self, from: Data(#"{"library":"fixture","path":"old.mp4","version":1,"modified":0}"#.utf8))
            precondition(legacy.tmdbEpisode == nil, "Old movie metadata remains readable")
        } else { fatalError("Expected matched German episode and fuzzy series name") }
        let noTitle = FilmSearchHint(path: "/Games of Thrones/S01/s01e01.mkv")
        if case .ambiguous = try await api.automaticMatch(noTitle) {} else { fatalError("No episode title requires confirmation") }
        print("PASS: episode filename variants, parent/grandparent series, folder conflicts, TV endpoints, fuzzy series + episode ranking, JSON compatibility")
        let decomposed = "\u{FEFF}U\u{0308}ber\u{00A0}den\u{200B} Wolken\u{00AD}"
        precondition(Array(TMDBSearchText.cleaned(decomposed).utf8) == Array("Über den Wolken".utf8), "Decomposed umlaut and invisible filename characters normalize to typed text")
        precondition(TMDBSearchText.cleaned("  All\t is\n lost ") == "All is lost", "Whitespace is collapsed")
        precondition(TMDBSearchText.queries("ÄÖÜ äöü ß ẞ").last == "AeOeUe aeoeue ss SS", "German transliteration retains umlauts and sharp-s variants")
        precondition(TMDBSearchText.queries("True Grit") == ["True Grit"], "Manual ASCII names are not reverse-rewritten")
        let umlautMatches = try await api.search(decomposed)
        precondition(umlautMatches.first?.id == 3, "Canonical no-match falls back to ASCII query")
        let typedMatches = try await api.search("Über den Wolken")
        precondition(typedMatches.map(\.id) == umlautMatches.map(\.id), "Original decomposed and retyped query have identical results")
        let asciiMatches = try await api.search("Ueber den Wolken")
        precondition(asciiMatches.first?.id == 3, "ASCII spelling works without rewriting the stored title")
        precondition(FilmTitle.normalized("U\u{0308}ber") == FilmTitle.normalized("Über"), "Automatic matching shares Unicode cleanup")
        let matches = try await api.search("All is lost")
        precondition(matches.count == 2 && matches[0].year == "2013", "Manual search retains differing years and TMDB ordering")
        switch try await api.automaticMatch(FilmSearchHint(path: "Filme/All is lost (2014).mp4")) {
        case .yearMismatch(let suggestions):
            precondition(suggestions.count == 2, "Differing-year suggestions retained")
        default: fatalError("Expected explicit year mismatch, without automatic assignment")
        }
        switch try await api.automaticMatch(FilmSearchHint(path: "Filme/All is lost (2013).mp4")) {
        case .found(let match): precondition(match.id == 1, "Exact title/year selected")
        default: fatalError("Expected exact year match")
        }
        func movie(_ id: Int, _ title: String, _ year: String, original: String? = nil) -> MovieMatch {
            MovieMatch(id: id, title: title, original_title: original, overview: nil,
                release_date: year.isEmpty ? nil : year + "-01-01", backdrop_path: nil, poster_path: nil)
        }
        let best = movie(10, "Die fabelhafte Welt der Amelie", "2001")
        let typo = ["Die fabelhafte Welt der Ameli"]
        let rated = TMDBRanking.rank([movie(11, "Ein anderer Film", "2001"), best], queries: typo, year: "2001")
        precondition(rated.first?.match.id == 10 && rated[0].titleSimilarity > 0.94, "Small spelling difference ranks above unrelated title")
        if case .found(let match) = TMDBRanking.automatic(rated) { precondition(match.id == 10) }
        else { fatalError("Clear long-title typo with matching year should be accepted") }
        let noYear = TMDBRanking.rank([best], queries: typo, year: "")
        if case .found = TMDBRanking.automatic(noYear) { fatalError("Fuzzy match without year must require confirmation") }
        let remakes = TMDBRanking.rank([movie(20, "The Thing", "1982"), movie(21, "The Thing", "2011")], queries: ["The Thing"], year: "")
        if case .ambiguous = TMDBRanking.automatic(remakes) {} else { fatalError("Remakes without a year remain ambiguous") }
        let missingYear = TMDBRanking.rank([best, movie(12, best.title, "")], queries: [best.title], year: "2001")
        if case .ambiguous = TMDBRanking.automatic(missingYear) {} else { fatalError("Identical rival with unknown year prevents assignment") }
        let sequels = TMDBRanking.rank([movie(30, "Rocky III", "1982"), movie(31, "Rocky IV", "1982")], queries: ["Rocky III"], year: "1982")
        precondition(sequels[1].numberConflict && sequels[0].score > sequels[1].score, "Different sequel numbers are penalized")
        let onlyWrongSequel = TMDBRanking.rank([movie(32, "Alien 4", "1992")], queries: ["Alien 3"], year: "1992")
        if case .noMatch = TMDBRanking.automatic(onlyWrongSequel) {} else { fatalError("Wrong numbered sequel cannot be automatically selected") }
        let original = TMDBRanking.rank([movie(40, "Die Verurteilten", "1994", original: "The Shawshank Redemption")], queries: ["The Shawshank Redemption"], year: "1994")
        precondition(original[0].exactTitle, "Original title participates in ranking")
        let unicode = TMDBRanking.rank([movie(41, "Über den Wolken", "2024")], queries: ["Ueber den Wolken"], year: "2024")
        precondition(unicode[0].exactTitle && unicode[0].points == 100, "Umlaut variants rank as exact")
        let context = TMDBRanking.rank([movie(42, "Blade Runner 2049", "2017")], queries: ["Blade Runner 2049", "2049"], year: "2017")
        precondition(context[0].exactTitle && !context[0].numberConflict, "Informative parent context is considered")
        let duplicates = TMDBRanking.rank([best, best], queries: typo, year: "2001")
        precondition(duplicates.count == 1, "Duplicate results from multiple queries cannot create false ambiguity")
        let tied = TMDBRanking.rank([movie(50, "Solaris", "1972"), movie(51, "Solaris", "2002")], queries: ["Solaris"], year: "")
        precondition(tied.map { $0.match.id } == [50, 51], "Equal scores retain provider order")
        let long = TMDBRanking.rank([movie(60, String(repeating: "a", count: 260) + "x", "2001")], queries: [String(repeating: "a", count: 260) + "y"], year: "2001")
        precondition(long[0].titleSimilarity <= 0.9, "Bounded edit work does not convert truncated titles into exact matches")
        print("PASS: relevance ranking, typo/year thresholds, ambiguity, remakes, sequel protection, original titles, Unicode, parent queries and deduplication")
        print("PASS: title-only TMDB requests, unfiltered manual results, year-mismatch diagnosis and exact automatic match")
    }
}
