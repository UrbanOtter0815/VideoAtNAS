import SwiftUI
import AVKit
import UIKit

@MainActor
struct LibraryView: View {
    @EnvironmentObject var model: LibraryModel
    @State private var tab = 0
    @State private var folder = ""
    @State private var search = ""
    @State private var showSettings = false
    @State private var editing: Video?
    @State private var details: Video?
    @State private var showAbout = false
    @State private var showScanReport = false
    @State private var showPlaybackReport = false
    private enum FocusTarget: Hashable {
        case film(String)
        case folder(String)
        case parent
        case search
        case tab(Int)
        case scanReport
        case play(String)
        case edit(String)
    }
    @FocusState private var focused: FocusTarget?
    @State private var focusRequest = UUID()
    @State private var returnFocusFolder: String?
    // A different folder owns a fresh scroll viewport and lazy-grid cache.
    // Selection/artwork updates must retain the viewport within that folder.
    private struct GalleryLocation: Hashable {
        let tab: Int
        let folder: String
    }
    private var galleryLocation: GalleryLocation {
        GalleryLocation(tab: tab, folder: tab == 1 ? folder : "")
    }
    private var selected: Video? { model.videos.first { $0.id == model.selected } }
    private var visible: [Video] {
        model.videos.filter { video in
            (tab != 1 || (video.parent == folder && (model.folderVideoPaths[folder]?.contains(video.path) ?? true))) && (tab != 2 || video.resume > 5) &&
            (search.isEmpty || video.displayTitle.localizedCaseInsensitiveContains(search))
        }
    }
    private var subfolders: [String] {
        let prefix = folder.isEmpty ? "" : folder + "/"
        if let directories = model.folderDirectories[folder] { return directories }
        return Set(model.videos.compactMap { video -> String? in
            guard video.path.hasPrefix(prefix) else { return nil }
            let remainder = String(video.path.dropFirst(prefix.count)).split(separator: "/")
            return remainder.count > 1 ? NASPath.join(folder, String(remainder[0])) : nil
        }).sorted()
    }
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.045, green: 0.07, blue: 0.12), .black], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 26) {
                header
                HStack {
                    VStack(alignment: .leading) {
                        Text(tab == 1 ? "Ordner auf dem NAS" : tab == 2 ? "Weitersehen" : "Deine Filmbibliothek").font(.system(size: 42, weight: .bold))
                        Text(tab == 1 ? (folder.isEmpty ? "/" : folder) : "Alle Unterordner · \(model.videos.count) Videos").foregroundStyle(.secondary)
                    }
                    Spacer()
                    TextField("Film suchen", text: $search).frame(width: 330)
                        .focused($focused, equals: .search)
                        .onMoveCommand { direction in
                            if direction == .left { focused = .tab(tab) }
                            else if direction == .down {
                                if let first = visible.first { focused = .film(first.id) }
                                else if tab == 1, let first = subfolders.first { focused = .folder(first) }
                            }
                        }
                }
                HStack(alignment: .top, spacing: 36) {
                    if tab == 1 { folderBrowser.frame(width: 320) }
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 22), count: 3), spacing: 26) {
                            ForEach(visible) { video in
                                Button {
                                    if model.selected != video.id { model.selected = video.id }
                                    if !model.busy { details = video }
                                } label: {
                                    VStack(alignment: .leading, spacing: 10) {
                                        FilmImage(image: model.image(for: video)).aspectRatio(16 / 9, contentMode: .fit)
                                        Text(video.displayTitle).font(.system(size: 20, weight: .semibold)).lineLimit(2)
                                        Text([video.info.year, video.duration == nil ? (video.path as NSString).pathExtension.uppercased() : video.durationLabel].filter { !$0.isEmpty }.joined(separator: " · "))
                                            .font(.system(size: 17)).foregroundStyle(.secondary).lineLimit(1)
                                    }.padding(10)
                                }
                                .buttonStyle(.card).focused($focused, equals: .film(video.id))
                                .onMoveCommand { direction in
                                    let columns = 3
                                    if direction == .right,
                                       let index = visible.firstIndex(where: { $0.id == video.id }),
                                       index % columns == columns - 1 || index == visible.count - 1 {
                                        focused = .tab(tab)
                                    } else if direction == .left, tab == 1,
                                       let index = visible.firstIndex(where: { $0.id == video.id }), index % columns == 0 {
                                        focused = subfolders.first.map { .folder($0) } ?? .parent
                                    } else if direction == .down, !model.scanReport.isEmpty,
                                       let index = visible.firstIndex(where: { $0.id == video.id }),
                                       index + columns >= visible.count {
                                        focused = .scanReport
                                    }
                                }
                                .contextMenu {
                                    Button("Abspielen") { Task { await model.play(video) } }.disabled(model.busy)
                                    Button("Details bearbeiten") { editing = video }.disabled(model.busy)
                                    Button("Tonbericht der letzten Wiedergabe") { showPlaybackReport = true }
                                }
                            }
                        }.padding(14)
                        if visible.isEmpty {
                            VStack(spacing: 24) {
                                Image(systemName: "film.stack").font(.system(size: 80)).foregroundStyle(.cyan)
                                Text(model.videos.isEmpty ? "Deine Filme warten auf dich" : "Keine passenden Videos").font(.title2)
                                Text(model.videos.isEmpty ? "NAS unter Einstellungen einrichten.\nDanach dort Cleanup Metadaten starten.\nAlle Unterordner werden berücksichtigt." : "Andere Ansicht oder Suche wählen.")
                                    .multilineTextAlignment(.center).foregroundStyle(.secondary)
                                if !model.settings.isConfigured { Button("NAS einrichten") { showSettings = true } }
                            }.frame(maxWidth: .infinity).padding(60)
                        }
                    }
                    .id(galleryLocation)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .focusSection()

                }
                Spacer(minLength: 0)
                HStack {
                    if model.busy { ProgressView().padding(.trailing, 12) }
                    Spacer()
                    if !model.scanReport.isEmpty {
                        Button("Abgleichbericht") { showScanReport = true }.font(.system(size: 21))
                            .focused($focused, equals: .scanReport)
                            .onMoveCommand { direction in
                                if direction == .up {
                                    if let video = visible.first(where: { $0.id == model.selected }) ?? visible.first {
                                        focused = .film(video.id)
                                    } else {
                                        focused = .search
                                    }
                                }
                            }
                    }
                    if let amount = model.downloadProgress { ProgressView(value: amount).frame(width: 220); Text("\(Int(amount * 100)) %").font(.caption) }
                }
                .focusSection()
            }.padding(.horizontal, 60).padding(.vertical, 40)
                .disabled(details != nil)
                .accessibilityHidden(details != nil)
            if let video = details {
                Color.black.opacity(0.6).ignoresSafeArea()
                FilmDetailsWindow(video: model.videos.first(where: { $0.id == video.id }) ?? video,
                    close: { closeDetails(video) },
                    play: {
                        closeDetails(video)
                        Task { await Task.yield(); await model.play(video) }
                    }, edit: {
                        closeDetails(video)
                        Task { @MainActor in await Task.yield(); editing = video }
                    })
                    .id(video.id)
            }
        }
        .task(id: galleryLocation) { if tab == 1 { await model.refreshFolder(folder) } }
        .onChange(of: focused) {
            if case .film(let id)? = focused, model.selected != id,
               visible.contains(where: { $0.id == id }) { model.selected = id }
        }
        .onChange(of: tab) {
            if tab == 1 { openFolder(NASPath.join(model.settings.root)) }
        }
        .sheet(isPresented: $showSettings) { SettingsView().environmentObject(model) }
        .sheet(item: $editing, onDismiss: {
            if let selected { returnToFilm(selected) }
        }) { video in FilmEditor(video: video).id(video.id).environmentObject(model) }
        .sheet(isPresented: $showScanReport, onDismiss: { focused = .scanReport }) {
            ScanReportView(report: model.scanReport)
        }
        .sheet(isPresented: $showPlaybackReport) {
            ScanReportView(report: model.playbackReport, title: "Ton / Wiedergabebericht")
        }
        .sheet(isPresented: $showAbout) { AboutView() }
        .fullScreenCover(item: $model.playback, onDismiss: {
            if let selected { returnToFilm(selected) }
        }) { session in PlaybackView(session: session).environmentObject(model) }
        .alert("Video@NAS", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("OK") { model.error = nil }
        } message: { Text(model.error ?? "") }
    }
    private func openFolder(_ path: String, returningTo child: String? = nil) {
        // Compute the new selection from the destination, not from the old
        // view's derived list while SwiftUI is reconciling state and focus.
        let destination = NASPath.join(path)
        let first = model.videos.first { $0.parent == destination }
        focused = nil
        returnFocusFolder = child
        folder = destination
        search = ""
        model.selected = first?.id
        focusRequest = UUID()
    }
    private var folderBrowser: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ordner auswählen").font(.system(size: 23, weight: .semibold))
            ScrollViewReader { proxy in
            List {
                if folder != NASPath.join(model.settings.root) {
                    Button {
                        let child = folder
                        openFolder((child as NSString).deletingLastPathComponent, returningTo: child)
                    } label: {
                        Label("Übergeordneter Ordner", systemImage: "arrow.up")
                            .font(.system(size: 21)).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .focused($focused, equals: .parent)
                }
                ForEach(subfolders, id: \.self) { path in
                    Button { openFolder(path) } label: {
                        Label((path as NSString).lastPathComponent, systemImage: "folder.fill")
                            .font(.system(size: 23)).lineLimit(2)
                            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                    }
                    .id(path)
                    .focused($focused, equals: .folder(path))
                }
            }
            .id(folder)
            .task(id: focusRequest) {
                guard tab == 1, !showScanReport, details == nil else { return }
                let request = focusRequest
                await Task.yield()
                guard !Task.isCancelled, request == focusRequest, tab == 1, !showScanReport, details == nil else { return }
                let target = returnFocusFolder.flatMap { subfolders.contains($0) ? $0 : nil } ?? subfolders.first
                if let target {
                    // Instantiate an offscreen row before restoring its focus.
                    proxy.scrollTo(target, anchor: .center)
                    await Task.yield()
                    guard !Task.isCancelled, request == focusRequest, tab == 1, !showScanReport, details == nil else { return }
                    focused = .folder(target)
                } else if let first = visible.first { focused = .film(first.id) }
                else if folder != NASPath.join(model.settings.root) { focused = .parent }
            }
            }
            if subfolders.isEmpty { Text("Keine weiteren Unterordner").font(.system(size: 19)).foregroundStyle(.secondary) }
            Text("↑ ↓ Auswählen · Klick Öffnen\n→ Zu den Filmen")
                .font(.system(size: 18)).foregroundStyle(.secondary)
        }
        .focusSection()
    }
    private var libraryStatusColor: Color {
        if model.busy || model.folderRefreshing || model.metadataLoading { return .orange }
        if model.error != nil { return .red }
        return model.connected ? .green : .orange
    }
    private var libraryStatusLabel: String {
        if model.folderRefreshing { return "Ordner wird eingelesen" }
        if model.metadataLoading { return "Metadaten werden ergänzt" }
        if model.scanning { return "Bibliothek wird aktualisiert" }
        if model.busy { return "Verarbeitung läuft" }
        if model.error != nil { return "Fehler · siehe Statusmeldung" }
        if !model.settings.isConfigured { return "NAS noch nicht eingerichtet" }
        return model.connected ? "NAS verbunden" : "NAS-Verbindung nicht geprüft"
    }
    private var header: some View {
        HStack(spacing: 24) {
            Image("BrandMark").resizable().scaledToFit().frame(width: 80, height: 48)
            Text("Video@NAS").font(.system(size: 34, weight: .bold))
            Spacer()
            ForEach(Array(["Alle Filme", "Ordner", "Weitersehen"].enumerated()), id: \.offset) { index, name in
                Button(name) { tab = index }.tint(tab == index ? .cyan : .gray)
                    .focused($focused, equals: .tab(index))
            }
            Spacer()
            HStack(spacing: 9) {
                Circle().fill(libraryStatusColor).frame(width: 14, height: 14)
                Text(libraryStatusLabel).font(.system(size: 19)).lineLimit(2)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Bibliotheksstatus: " + libraryStatusLabel)
            Button { showSettings = true } label: { Image(systemName: "gearshape") }.disabled(model.busy)
            Button { showAbout = true } label: { Image(systemName: "info.circle") }
        }.font(.system(size: 22))
    }
    private func closeDetails(_ video: Video) {
        details = nil
        returnToFilm(video)
    }
    private func returnToFilm(_ video: Video) {
        if let target = visible.first(where: { $0.id == video.id }) ?? visible.first {
            focused = .film(target.id)
        } else {
            focused = .search
        }
    }
}

@MainActor
private struct FilmDetailsWindow: View {
    @EnvironmentObject var model: LibraryModel
    let video: Video
    let close: () -> Void
    let play: () -> Void
    let edit: () -> Void
    private enum Action: Hashable { case play, edit, close }
    @FocusState private var focus: Action?
    var body: some View {
        HStack(alignment: .top, spacing: 32) {
            FilmImage(image: model.image(for: video))
                .aspectRatio(16 / 9, contentMode: .fit).frame(width: 370)
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    Text(video.displayTitle).font(.system(size: 32, weight: .bold)).lineLimit(2)
                    Spacer()
                    Button(action: close) { Image(systemName: "xmark") }
                        .accessibilityLabel("Schließen").focused($focus, equals: .close)
                }
                Text([video.info.year, video.info.genre, video.durationLabel].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.system(size: 20)).foregroundStyle(.secondary).lineLimit(2)
                ScrollView {
                    Text(video.info.overview.isEmpty ? "Noch keine Filminformationen. Über Details bearbeiten auf TMDB suchen oder eigene Angaben eintragen." : video.info.overview)
                        .font(.system(size: 22)).frame(maxWidth: .infinity, alignment: .leading)
                }.frame(height: 125).focusable()
                HStack(spacing: 24) {
                    Button(action: play) { Label(video.resume > 5 ? "Fortsetzen" : "Abspielen", systemImage: "play.fill") }
                        .focused($focus, equals: .play)
                    Button(action: edit) { Label("Details bearbeiten", systemImage: "pencil") }
                        .focused($focus, equals: .edit)
                }.font(.system(size: 21)).disabled(model.busy)
                Label(video.parent.isEmpty ? "/" : video.parent, systemImage: "folder")
                    .font(.system(size: 17)).foregroundStyle(.secondary).lineLimit(2)
            }.frame(maxWidth: .infinity)
        }
        .padding(36).frame(width: 1160)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(.white.opacity(0.2)))
        .shadow(color: .black.opacity(0.7), radius: 35, y: 15)
        .onExitCommand(perform: close)
        .task { await Task.yield(); if !Task.isCancelled { focus = .play } }
    }
}

@MainActor
private struct ScanReportView: View {
    @Environment(\.dismiss) private var dismiss
    let report: String
    var title = "Abgleichbericht"
    private enum FocusTarget: Hashable { case content, close }
    @FocusState private var focused: FocusTarget?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(title).font(.largeTitle)
            ScrollView {
                Text(report).font(.system(size: 23))
                    .frame(maxWidth: .infinity, alignment: .leading).padding()
            }
            .focusable()
            .focused($focused, equals: .content)
            Button("Schließen") { dismiss() }
                .focused($focused, equals: .close)
                .onMoveCommand { direction in
                    if direction == .up { focused = .content }
                }
        }
        .padding(60)
        .defaultFocus($focused, .content)
        .onExitCommand { dismiss() }
    }
}
@MainActor
struct FilmImage: View {
    let image: UIImage?
    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [Color(red: 0.08, green: 0.22, blue: 0.32), Color(red: 0.14, green: 0.09, blue: 0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
                if let image { Image(uiImage: image).resizable().scaledToFill().frame(width: geo.size.width, height: geo.size.height).clipped() }
                else { Image(systemName: "play.rectangle.fill").font(.system(size: 58)).foregroundStyle(.cyan.opacity(0.7)) }
            }.clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }
}
