import SwiftUI
import UIKit

@MainActor
struct FilmEditor: View {
    @EnvironmentObject var model: LibraryModel
    @Environment(\.dismiss) private var dismiss
    let video: Video
    @State private var baseline: Video?
    @State private var loadingBaseline = false
    @State private var info: FilmInfo
    @State private var online: FilmInfo?
    @State private var tmdbEpisode: EpisodeReference?
    @State private var tmdbID: Int?
    @State private var stagedImage: Data?
    @State private var previewImage: UIImage?
    @State private var actionTask: Task<Void, Never>?
    @State private var active = true
    @State private var source: String?
    @State private var query: String
    @State private var matches: [MovieMatch] = []
    @State private var ratings: [Int: RatedMovieMatch] = [:]
    @State private var searchOpen = false
    @State private var imageOpen = false
    @State private var stillSession: StillPickerSession?
    @State private var imagePath = ""
    @State private var working = false
    @State private var problem: String?
    @State private var searched = false
    @State private var searchProblem: String?
    private enum SearchFocus: Hashable { case query, search, back, match(Int) }
    @FocusState private var searchFocus: SearchFocus?
    init(video: Video) {
        self.video = video
        _info = State(initialValue: video.info)
        _online = State(initialValue: video.record?.online)
        _tmdbID = State(initialValue: video.record?.tmdbID)
        _tmdbEpisode = State(initialValue: video.record?.tmdbEpisode)
        _source = State(initialValue: video.record?.imageSource)
        _query = State(initialValue: video.record == nil || video.searchHint.episode != nil ? video.searchHint.title : video.displayTitle)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Details bearbeiten").font(.system(size: 44, weight: .bold))
            if loadingBaseline { ProgressView("Aktuelle Filminformationen vom NAS laden …") }
            if baseline == nil, !loadingBaseline {
                Button("NAS-Daten erneut laden") { Task { await loadBaseline() } }
            }
            Text(video.path).font(.system(size: 20)).foregroundStyle(.secondary).lineLimit(1)
            HStack(alignment: .top, spacing: 44) {
                VStack(alignment: .leading, spacing: 16) {
                    FilmImage(image: previewImage).aspectRatio(16 / 9, contentMode: .fit)
                    Button("Onlinebild / Film auf TMDB suchen") { searchOpen = true }.disabled(working || model.busy || baseline == nil)
                    Button("Standbild aus Video") {
                        stillSession = StillPickerSession(video: baseline ?? video)
                    }.disabled(working || model.busy || baseline == nil)
                    Button("Bild vom NAS wählen") { imageOpen = true }.disabled(working || model.busy || baseline == nil)
                    Text("Suchvorschlag: \(video.searchHint.title) \(video.searchHint.year)").font(.system(size: 20))
                    Text("Aus: \(video.searchHint.origin)").font(.system(size: 18)).foregroundStyle(.secondary).lineLimit(1)
                    Text("Bildquelle: \(source ?? "Noch kein Bild")").font(.system(size: 20)).foregroundStyle(.secondary)
                    if let progress = model.downloadProgress { ProgressView(value: progress); Text("Video laden: \(Int(progress * 100)) %").font(.caption) }
                }.frame(width: 500)
                VStack(alignment: .leading, spacing: 20) {
                    TextField("Titel", text: $info.title)
                    HStack(spacing: 24) {
                        TextField("Jahr", text: $info.year).frame(width: 210)
                        TextField("Genre", text: $info.genre)
                    }
                    Text("Beschreibung").font(.headline)
                    TextField("Beschreibung eingeben", text: $info.overview)
                    Text(info.overview.isEmpty ? "Noch keine Beschreibung" : info.overview).font(.system(size: 23)).foregroundStyle(.secondary).lineLimit(5)
                    Text("Metadaten: \(online == nil ? "Manuell" : "TMDB")\(video.record?.manual != nil ? " + eigene Angaben" : "")").font(.system(size: 20))
                    Text("\(video.durationLabel) · Aus Videodatei").font(.system(size: 20)).foregroundStyle(.secondary)
                    Text("Texteingabe über die tvOS-Tastatur oder dein gekoppeltes iPhone.").font(.system(size: 19)).foregroundStyle(.secondary)
                }.disabled(baseline == nil || working || model.busy)
            }
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Änderungen auf dem NAS speichern", systemImage: "externaldrive.connected.to.line.below")
                    Text("Eigene Angaben bleiben bei späteren Onlineaktualisierungen erhalten.").font(.system(size: 20)).foregroundStyle(.secondary)
                }
                Spacer()
                if working || model.busy { ProgressView() }
                Button("Abbrechen") { dismiss() }.disabled(working)
                Button("Speichern") { save() }.tint(.cyan).disabled(working || model.busy || baseline == nil || info.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(54).background(Color(red: 0.05, green: 0.075, blue: 0.12))
        .interactiveDismissDisabled(working || model.busy)
        .onAppear { active = true; previewImage = stagedImage.flatMap { Artwork.image(data: $0) } ?? model.image(for: baseline ?? video) }
        .task { await loadBaseline() }
        .onChange(of: stagedImage) { previewImage = stagedImage.flatMap { Artwork.image(data: $0) } ?? model.image(for: baseline ?? video) }
        .onDisappear {
            guard !searchOpen, !imageOpen, stillSession == nil else { return }
            active = false; actionTask?.cancel(); actionTask = nil
        }
        .sheet(isPresented: $searchOpen) { searchSheet }
        .sheet(isPresented: $imageOpen) { imageSheet }
        .sheet(item: $stillSession) { session in
            StillPicker(session: session) { data, seconds in
                guard stillSession?.id == session.id, session.video.id == video.id,
                      session.video.path == video.path else { return }
                stagedImage = data
                source = String(format: "Videostandbild bei %.2f s", seconds)
                stillSession = nil
            }.id(session.id).environmentObject(model)
        }
        .alert("Details bearbeiten", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK") { problem = nil }
        } message: { Text(problem ?? "") }
    }
    @MainActor
    private func loadBaseline() async {
        guard baseline == nil, !loadingBaseline else { return }
        loadingBaseline = true
        defer { loadingBaseline = false }
        do {
            let snapshot = try await model.editorSnapshot(video)
            try Task.checkCancellation()
            guard active else { return }
            // Initialize exactly once, before editing. Returning from the TMDB,
            // image or still sheet must never replace an unsaved draft/baseline.
            baseline = snapshot
            info = snapshot.info; online = snapshot.record?.online
            tmdbEpisode = snapshot.record?.tmdbEpisode; tmdbID = snapshot.record?.tmdbID; source = snapshot.record?.imageSource
            query = snapshot.record == nil ? snapshot.searchHint.title : snapshot.displayTitle
            previewImage = model.image(for: snapshot)
            problem = nil
        } catch {
            if active, !Task.isCancelled { problem = "Filminformationen konnten nicht vom NAS geladen werden: " + error.localizedDescription }
        }
    }
    private func perform(_ action: @escaping @MainActor () async throws -> Void) {
        guard !working, active else { return }
        working = true
        actionTask = Task {
            defer { working = false }
            do { try Task.checkCancellation(); try await action() }
            catch { if active, !Task.isCancelled { problem = error.localizedDescription } }
        }
    }
    private func save() {
        guard !working, !model.busy, active, let baseline else { return }
        working = true
        Task {
            let manual = info == online ? nil : info
            let result = await model.save(video: baseline, manual: manual, online: online, tmdbID: tmdbID, image: stagedImage, source: source, tmdbEpisode: tmdbEpisode)
            working = false
            if result { dismiss() } else { problem = model.error; model.error = nil }
        }
    }
    private var searchSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Film auf TMDB zuordnen").font(.largeTitle)
            Text("Suche ohne Jahresfilter. Erkanntes Jahr: \(video.searchHint.year.isEmpty ? "unbekannt" : video.searchHint.year). Treffer werden nach Titelähnlichkeit und Jahr bewertet. Bitte die Zuordnung bestätigen.").font(.system(size: 21)).foregroundStyle(.secondary)
            HStack {
                TextField("Filmtitel", text: $query)
                    .onSubmit { if !working { runSearch() } }
                    .focused($searchFocus, equals: .query)
                    .onMoveCommand { direction in
                        if direction == .down, let first = matches.first { searchFocus = .match(first.id) }
                        else if direction == .right { searchFocus = .search }
                    }
                Button("Suchen") {
                    runSearch()
                }
                .focused($searchFocus, equals: .search)
                .onMoveCommand { direction in
                    if direction == .left { searchFocus = .query }
                    else if direction == .down, let first = matches.first { searchFocus = .match(first.id) }
                }
            }.focusSection()
            if working { ProgressView("TMDB-Abfrage läuft …") }
            if !matches.isEmpty { Text("Bis zu sechs Treffer · Film auswählen, um Metadaten und Bild zu übernehmen.").font(.system(size: 21)).foregroundStyle(.secondary) }
            if let searchProblem { Text(searchProblem).foregroundStyle(.orange) }
            else if matches.isEmpty, !working {
                Text(searched ? "Keine Treffer für diesen Titel. Titel kürzen oder alternative Schreibweise versuchen. Das Jahr schränkt diese Suche nicht ein." : "Titel eingeben und Suchen wählen. Das erkannte Jahr wird nicht als Suchfilter verwendet.").foregroundStyle(.secondary)
            }
            ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 32), GridItem(.flexible(), spacing: 32)], spacing: 20) {
                    ForEach(matches) { match in
                        Button {
                            perform {
                                let details = try await TMDB(token: Secrets.read("tmdb")).details(match.id, episode: match.episode)
                                let image = try await LibraryModel.fetchImage(details.backdrop_path ?? details.poster_path)
                                try Task.checkCancellation()
                                guard active else { return }
                                online = details.info; info = details.info; tmdbID = details.id; tmdbEpisode = match.episode
                                if let image { stagedImage = image; source = "TMDB" }
                                searchOpen = false
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(match.episode.map { "\(match.title) · \($0.label)" } ?? "\(match.title) (\(match.year))").font(.system(size: 22, weight: .semibold)).lineLimit(2)
                                if let rating = ratings[match.id] {
                                    Text("\(rating.points)/100 Punkte · \(rating.explanation)")
                                        .font(.system(size: 17)).lineLimit(2).foregroundStyle(.secondary)
                                }
                                Text(match.episodeTitle ?? match.overview ?? "").font(.system(size: 18)).lineLimit(2).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, minHeight: 166, maxHeight: 166, alignment: .topLeading)
                                .padding(12)
                        }
                        .buttonStyle(.card)
                        .disabled(working)
                        .id(match.id)
                        .focused($searchFocus, equals: .match(match.id))
                        .onMoveCommand { direction in
                            guard let index = matches.firstIndex(where: { $0.id == match.id }) else { return }
                            switch direction {
                            case .up: searchFocus = index >= 2 ? .match(matches[index - 2].id) : (index % 2 == 0 ? .query : .search)
                            case .down: searchFocus = index + 2 < matches.count ? .match(matches[index + 2].id) : .back
                            case .left: if index % 2 == 1 { searchFocus = .match(matches[index - 1].id) }
                            case .right: if index % 2 == 0, index + 1 < matches.count { searchFocus = .match(matches[index + 1].id) }
                            default: break
                            }
                        }
                    }
                }.padding(12)
            }.focusSection()
            .onChange(of: searchFocus) {
                if case .match(let id)? = searchFocus { proxy.scrollTo(id, anchor: .center) }
            }
            }
            if let problem { Text(problem).foregroundStyle(.orange) }
            Button("Zurück") { searchOpen = false }.disabled(working)
                .focused($searchFocus, equals: .back)
                .onMoveCommand { direction in
                    if direction == .up, let last = matches.last { searchFocus = .match(last.id) }
                    else if direction == .left { searchFocus = .query }
                }
        }.padding(44).interactiveDismissDisabled(working)
        .task(id: working) {
            guard !working else { return }
            await Task.yield()
            guard !Task.isCancelled else { return }
            searchFocus = matches.first.map { .match($0.id) } ?? .query
        }
    }
    private func runSearch() {
        let title = TMDBSearchText.cleaned(query)
        guard !title.isEmpty else { searchProblem = "Bitte einen Filmtitel eingeben."; return }
        guard !working, active else { return }
        matches = []; ratings = [:]; searchProblem = nil; problem = nil; searched = false; working = true
        actionTask = Task {
            defer { working = false }
            do {
                let result = try await TMDB(token: Secrets.read("tmdb")).rankedSearch(title, hint: video.searchHint)
                try Task.checkCancellation()
                guard active else { return }
                let ranked = Array(result.prefix(6))
                ratings = Dictionary(uniqueKeysWithValues: ranked.map { ($0.match.id, $0) })
                matches = ranked.map(\.match); searched = true
            } catch { if active, !Task.isCancelled { searchProblem = error.localizedDescription } }
        }
    }
    private var imageSheet: some View {
        VStack(alignment: .leading, spacing: 30) {
            Text("Bild vom NAS wählen").font(.largeTitle)
            Text("Pfad innerhalb derselben Freigabe, z. B. Bilder/Filmcover.jpg. Unterstützt JPEG und PNG.")
            TextField("Relativer Bildpfad", text: $imagePath)
            if working { ProgressView() }
            if let problem { Text(problem).foregroundStyle(.orange) }
            HStack {
                Button("Zurück") { imageOpen = false }.disabled(working)
                Button("Bild übernehmen") {
                    perform { stagedImage = try await model.nasImage(imagePath); source = "Eigenes NAS-Bild"; imageOpen = false }
                }
            }
        }.padding(44).interactiveDismissDisabled(working)
    }
}
