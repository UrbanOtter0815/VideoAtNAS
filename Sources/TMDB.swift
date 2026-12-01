import Foundation

struct MovieMatch: Decodable, Identifiable {
    let id: Int
    let title: String
    let original_title: String?
    let overview: String?
    let release_date: String?
    let backdrop_path: String?
    let poster_path: String?
    var episode: EpisodeReference? = nil
    var episodeTitle: String? = nil
    var year: String { String((release_date ?? "").prefix(4)) }
}
struct MovieDetails: Decodable {
    struct Genre: Decodable { let name: String }
    let id: Int
    let title: String
    let overview: String
    let release_date: String?
    let genres: [Genre]
    let backdrop_path: String?
    let poster_path: String?
    var info: FilmInfo { FilmInfo(title: title, year: String((release_date ?? "").prefix(4)), genre: genres.map(\.name).joined(separator: ", "), overview: overview) }
}

/// Local relevance points, not a probability or a TMDB user rating.
struct RatedMovieMatch {
    let match: MovieMatch
    let titleSimilarity: Double
    let exactTitle: Bool
    let numberConflict: Bool
    let expectedYear: String
    var episodeSimilarity: Double? = nil
    var episodeConfirmed = false
    var folderConflict = false
    var yearMatches: Bool { !expectedYear.isEmpty && match.year == expectedYear }
    var yearConflicts: Bool { !expectedYear.isEmpty && !match.year.isEmpty && match.year != expectedYear }
    var score: Double {
        if match.episode != nil {
            let value = titleSimilarity * 0.65 + (episodeSimilarity ?? 0) * 0.35
            return value * (folderConflict ? 0.7 : 1)
        }
        if numberConflict { return titleSimilarity * 0.45 }
        if expectedYear.isEmpty { return titleSimilarity }
        if yearMatches { return titleSimilarity * 0.85 + 0.15 }
        return titleSimilarity * (yearConflicts ? 0.72 : 0.85)
    }
    var points: Int { Int((score * 100).rounded()) }
    var explanation: String {
        var parts = [exactTitle ? "Titel stimmt" : (titleSimilarity >= 0.58 ? "Titel ähnlich" : "Titel schwach passend")]
        if match.episode != nil {
            parts.append(episodeConfirmed ? "Staffel/Folge vorhanden" : "Folge nicht gefunden")
            if let episodeSimilarity { parts.append(episodeSimilarity >= 0.9 ? "Episodentitel stimmt" : "Episodentitel abweichend") }
            if folderConflict { parts.append("Staffelordner widerspricht Dateiname") }
        }
        if numberConflict { parts.append("Nummer im Titel weicht ab") }
        if yearMatches { parts.append("Jahr stimmt") }
        else if yearConflicts { parts.append("Jahr weicht ab") }
        else if !expectedYear.isEmpty { parts.append("Jahr unbekannt") }
        return parts.joined(separator: " · ")
    }
}

enum TMDBRanking {
    static func rank(_ matches: [MovieMatch], queries: [String], year: String) -> [RatedMovieMatch] {
        let normalized = Array(Set(queries.map(FilmTitle.normalized).filter { !$0.isEmpty }))
        var seen = Set<Int>()
        return matches.filter { seen.insert($0.id).inserted }.map { match in
            let titles = [match.title, match.original_title ?? ""].map(FilmTitle.normalized).filter { !$0.isEmpty }
            var best = 0.0
            var exact = false
            var conflict = true
            for query in normalized {
                for title in titles {
                    let differs = numbers(query) != numbers(title)
                    let value = similarity(query, title)
                    // Prefer an equivalent-number title over a conflicting sequel.
                    if (conflict && !differs) || (conflict == differs && value > best) {
                        best = value; conflict = differs
                    }
                    if query == title { exact = true }
                }
            }
            return RatedMovieMatch(match: match, titleSimilarity: best, exactTitle: exact,
                numberConflict: conflict, expectedYear: year)
        }.enumerated().sorted {
            if abs($0.element.score - $1.element.score) > 0.000001 { return $0.element.score > $1.element.score }
            return $0.offset < $1.offset // Keep TMDB order for equal scores.
        }.map(\.element)
    }

    static func automatic(_ ranked: [RatedMovieMatch]) -> TMDB.AutomaticResult {
        let plausible = ranked.filter { !$0.numberConflict && $0.titleSimilarity >= 0.58 }
        let eligible = plausible.filter { $0.expectedYear.isEmpty || $0.yearMatches }
        guard let best = eligible.first else {
            let otherYears = plausible.filter(\.yearConflicts)
            return otherYears.isEmpty ? .noMatch : .yearMismatch(Array(otherYears.prefix(6).map(\.match)))
        }
        // Without a year, exact titles only. Fuzzy assignment requires a known
        // matching year, a long title and a clear lead over every plausible rival.
        let strong = best.exactTitle || (best.yearMatches && best.titleSimilarity >= 0.94 && FilmTitle.normalized(best.match.title).count >= 12)
        let rivals = plausible.filter { $0.match.id != best.match.id && !$0.yearConflicts }
        let clearLead = rivals.allSatisfy {
            !($0.exactTitle && !best.expectedYear.isEmpty && $0.match.year.isEmpty) && best.score - $0.score >= 0.08
        }
        return strong && clearLead ? .found(best.match) : .ambiguous
    }

    private static func numbers(_ text: String) -> [String] {
        let romans: Set<String> = ["ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x"]
        return text.split(separator: " ").map(String.init).filter {
            $0.allSatisfy(\.isNumber) || romans.contains($0)
        }.sorted()
    }
    static func similarity(_ left: String, _ right: String) -> Double {
        if left == right { return 1 }
        // Bound quadratic edit work for unusually long filenames/search input.
        let a = Array(left.prefix(256)), b = Array(right.prefix(256))
        guard !a.isEmpty, !b.isEmpty else { return 0 }
        var previous = Array(0...b.count)
        for (i, character) in a.enumerated() {
            var row = [i + 1]
            for (j, other) in b.enumerated() {
                row.append(min(row[j] + 1, min(previous[j + 1] + 1, previous[j] + (character == other ? 0 : 1))))
            }
            previous = row
        }
        let edit = 1 - Double(previous[b.count]) / Double(max(a.count, b.count))
        let first = Set(left.split(separator: " ")), second = Set(right.split(separator: " "))
        let token = 2 * Double(first.intersection(second).count) / Double(max(1, first.count + second.count))
        // Word order contributes but a shared single word cannot dominate.
        let score = max(edit, 0.65 * token + 0.35 * edit)
        return left.count > 256 || right.count > 256 ? min(0.9, score) : score
    }
}
struct TMDB {
    let token: String
    var session: URLSession = .shared
    private func request<T: Decodable>(_ endpoint: String, query: [URLQueryItem] = [], allowMissing: Bool = false) async throws -> T {
        guard !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AppError.message("Bitte in den Einstellungen einen TMDB Read Access Token hinterlegen.") }
        var components = URLComponents(string: "https://api.themoviedb.org/3/" + endpoint)!
        components.queryItems = query + [URLQueryItem(name: "language", value: "de-DE")]
        var request = URLRequest(url: components.url!); request.timeoutInterval = 30
        request.setValue("Bearer " + token.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw AppError.message("TMDB liefert keine gültige HTTP-Antwort.") }
        if http.statusCode == 401 || http.statusCode == 403 {
            throw AppError.message("TMDB-Zugang abgelehnt (HTTP \(http.statusCode)). Bitte den langen API Read Access Token verwenden; ein kurzer API-Key funktioniert in diesem Feld nicht.")
        }
        if allowMissing && http.statusCode == 404 { throw MissingEpisode() }
        guard http.statusCode == 200 else { throw AppError.message("TMDB-Abfrage fehlgeschlagen (HTTP \(http.statusCode)). Später erneut abgleichen.") }
        return try JSONDecoder().decode(T.self, from: data)
    }
    func search(_ title: String, requireComplete: Bool = false) async throws -> [MovieMatch] {
        let queries = TMDBSearchText.queries(title)
        guard !queries.isEmpty else { throw AppError.message("Bitte einen Filmtitel eingeben.") }
        for query in queries {
            try Task.checkCancellation()
            let matches = try await searchPages(query, requireComplete: requireComplete)
            // Preserve TMDB ordering and original spelling results. Only retry
            // transliteration after an empty result, never after a network error.
            if !matches.isEmpty { return matches }
        }
        return []
    }
    private func searchPages(_ title: String, requireComplete: Bool) async throws -> [MovieMatch] {
        struct Results: Decodable { let results: [MovieMatch]; let total_pages: Int? }
        let result: Results = try await request("search/movie", query: [URLQueryItem(name: "query", value: title), URLQueryItem(name: "include_adult", value: "false")])
        if !requireComplete { return result.results }
        let pages = result.total_pages ?? 1
        guard pages <= 5 else { throw AppError.message("TMDB-Suche ist zu allgemein (mehr als 5 Ergebnisseiten). Bitte manuell mit genauerem Titel suchen.") }
        var matches = result.results
        if pages > 1 {
            for page in 2...pages {
                try Task.checkCancellation()
                let next: Results = try await request("search/movie", query: [URLQueryItem(name: "query", value: title), URLQueryItem(name: "include_adult", value: "false"), URLQueryItem(name: "page", value: String(page))])
                matches.append(contentsOf: next.results)
            }
        }
        return matches
    }
    func validateAccess() async throws {
        struct Configuration: Decodable {}
        let _: Configuration = try await request("configuration")
    }
    enum AutomaticResult { case found(MovieMatch), noMatch, ambiguous, yearMismatch([MovieMatch]) }
    func automaticMatch(_ hint: FilmSearchHint) async throws -> AutomaticResult {
        if hint.episode != nil {
            let ranked = try await rankedSearch(hint.title, hint: hint, complete: true)
            guard let best = ranked.first else { return .noMatch }
            let strongSeries = best.exactTitle || best.titleSimilarity >= 0.9
            let strongEpisode = best.episodeConfirmed && (best.episodeSimilarity ?? 0) >= 0.9
            let clear = ranked.dropFirst().allSatisfy { best.score - $0.score >= 0.08 }
            return strongSeries && strongEpisode && !best.folderConflict && !best.numberConflict && clear ? .found(best.match) : .ambiguous
        }
        var candidates: [MovieMatch] = []
        for query in hint.queries {
            try Task.checkCancellation()
            candidates.append(contentsOf: try await search(query, requireComplete: true))
        }
        return TMDBRanking.automatic(TMDBRanking.rank(candidates, queries: hint.queries, year: hint.year))
    }
    private struct MissingEpisode: Error {}
    private struct TVMatch: Decodable {
        let id: Int
        let name: String
        let original_name: String?
        let overview: String?
        let first_air_date: String?
        let backdrop_path: String?
        let poster_path: String?
        func match(_ reference: EpisodeReference) -> MovieMatch {
            MovieMatch(id: id, title: name, original_title: original_name, overview: overview,
                       release_date: first_air_date, backdrop_path: backdrop_path, poster_path: poster_path, episode: reference)
        }
    }
    private struct EpisodeDetails: Decodable {
        let name: String
        let overview: String?
        let air_date: String?
        let still_path: String?
        let season_number: Int
        let episode_number: Int
    }
    private func episodeDetails(_ id: Int, _ reference: EpisodeReference) async throws -> EpisodeDetails {
        let value: EpisodeDetails = try await request("tv/\(id)/season/\(reference.season)/episode/\(reference.episode)", allowMissing: true)
        guard value.season_number == reference.season, value.episode_number == reference.episode else { throw MissingEpisode() }
        return value
    }
    func rankedSearch(_ title: String, hint: FilmSearchHint, complete: Bool = false) async throws -> [RatedMovieMatch] {
        guard let episode = hint.episode else {
            let matches = try await search(title, requireComplete: complete)
            let queries = FilmTitle.normalized(title) == FilmTitle.normalized(hint.title) ? hint.queries : [title]
            return TMDBRanking.rank(matches, queries: queries, year: hint.year)
        }
        guard !title.isEmpty else { return [] }
        struct Results: Decodable { let results: [TVMatch]; let total_pages: Int? }
        var matches: [MovieMatch] = []
        for query in TMDBSearchText.queries(title) {
            let items = [URLQueryItem(name: "query", value: query), URLQueryItem(name: "include_adult", value: "false")]
            let first: Results = try await request("search/tv", query: items)
            let pages = complete ? (first.total_pages ?? 1) : 1
            guard pages <= 5 else { throw AppError.message("Seriensuche zu allgemein. Bitte den Seriennamen genauer eingeben.") }
            matches = first.results.map { $0.match(episode.reference) }
            if pages > 1 {
                for page in 2...pages {
                    try Task.checkCancellation()
                    let next: Results = try await request("search/tv", query: items + [URLQueryItem(name: "page", value: String(page))])
                    matches += next.results.map { $0.match(episode.reference) }
                }
            }
            if !matches.isEmpty { break }
        }
        // Bound episode requests. Automatic never commits if not all candidates
        // have been examined; manual search still displays its best six choices.
        let initial = TMDBRanking.rank(matches, queries: [title], year: "")
        if complete && initial.count > 20 { return [] }
        var rated: [RatedMovieMatch] = []
        for var rating in initial.prefix(complete ? 20 : 6) {
            try Task.checkCancellation()
            rating.folderConflict = episode.folderConflict
            do {
                let details = try await episodeDetails(rating.match.id, episode.reference)
                var match = rating.match
                match.episodeTitle = details.name
                rating = RatedMovieMatch(match: match, titleSimilarity: rating.titleSimilarity, exactTitle: rating.exactTitle,
                    numberConflict: rating.numberConflict, expectedYear: "", episodeSimilarity: episode.title.isEmpty ? nil :
                        TMDBRanking.similarity(FilmTitle.normalized(episode.title), FilmTitle.normalized(details.name)),
                    episodeConfirmed: true, folderConflict: episode.folderConflict)
            } catch is MissingEpisode {
                // A genuine 404 is a mismatch; auth/network/JSON errors propagate.
            }
            rated.append(rating)
        }
        return rated.enumerated().sorted {
            if abs($0.element.score - $1.element.score) > 0.000001 { return $0.element.score > $1.element.score }
            return $0.offset < $1.offset
        }.map(\.element)
    }
    func details(_ id: Int, episode: EpisodeReference? = nil) async throws -> MovieDetails {
        guard let episode else { return try await request("movie/\(id)") }
        struct Series: Decodable {
            let name: String
            let genres: [MovieDetails.Genre]
            let backdrop_path: String?
            let poster_path: String?
        }
        let series: Series = try await request("tv/\(id)")
        let detail = try await episodeDetails(id, episode)
        return MovieDetails(id: id, title: series.name + " – " + episode.label + " – " + detail.name,
            overview: detail.overview ?? "", release_date: detail.air_date, genres: series.genres,
            backdrop_path: detail.still_path ?? series.backdrop_path, poster_path: series.poster_path)
    }
    static func image(_ path: String) async throws -> Data {
        guard path.hasPrefix("/"), !path.contains(".."), let url = URL(string: "https://image.tmdb.org/t/p/w780" + path) else { throw AppError.message("Ungültiger TMDB-Bildpfad.") }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= 30_000_000 else { throw AppError.message("TMDB-Bild konnte nicht geladen werden.") }
        return data
    }
}
