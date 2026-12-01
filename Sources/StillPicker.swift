import SwiftUI
import AVKit
import UniformTypeIdentifiers

/// AVFoundation requests byte ranges, including container indexes at the end.
/// No complete playback download is created for the preview.
@MainActor
final class PreviewRangeLoader: NSObject, @preconcurrency AVAssetResourceLoaderDelegate {
    let video: Video
    let client: NASClient
    private var requests: [ObjectIdentifier: Task<Void, Never>] = [:]
    private var loading: [ObjectIdentifier: AVAssetResourceLoadingRequest] = [:]
    private var stopped = false
    private var transferred = 0
    // Prevent unbounded speculative reads by a malformed/unsupported container.
    private let budget: Int?
    init(video: Video, client: NASClient, budget: Int? = 256 * 1_024 * 1_024) {
        self.video = video; self.client = client; self.budget = budget
    }

    func asset() -> AVURLAsset {
        let ext = (video.path as NSString).pathExtension.lowercased()
        let asset = AVURLAsset(url: URL(string: "naspreview://video/\(UUID().uuidString)/preview.\(ext)")!)
        asset.resourceLoader.setDelegate(self, queue: .main)
        return asset
    }
    func resourceLoader(_ resourceLoader: AVAssetResourceLoader,
                        shouldWaitForLoadingOfRequestedResource request: AVAssetResourceLoadingRequest) -> Bool {
        guard !stopped else { return false }
        let key = ObjectIdentifier(request)
        loading[key] = request
        requests[key] = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.requests[key] = nil; self.loading[key] = nil }
            do {
                if let info = request.contentInformationRequest {
                    let ext = (self.video.path as NSString).pathExtension
                    info.contentType = UTType(filenameExtension: ext)?.identifier ?? UTType.movie.identifier
                    info.contentLength = self.video.size
                    info.isByteRangeAccessSupported = true
                }
                if let dataRequest = request.dataRequest {
                    let start = max(dataRequest.requestedOffset, dataRequest.currentOffset)
                    let range = try PreviewBounds.bytes(offset: start,
                        requestedOffset: dataRequest.requestedOffset, length: dataRequest.requestedLength,
                        toEnd: dataRequest.requestsAllDataToEndOfResource, size: self.video.size)
                    var offset = range.lowerBound
                    while offset < range.upperBound {
                        try Task.checkCancellation()
                        guard !self.stopped, !request.isCancelled else { return }
                        let end = min(range.upperBound, offset + 262_144)
                        if let budget = self.budget, self.transferred > budget - Int(end - offset) {
                            throw AppError.message("Die Vorschau benötigt mehr als 256 MB. Bitte ein Onlinebild oder ein eigenes NAS-Bild wählen.")
                        }
                        // Reserve before await so concurrent AVFoundation requests share one limit.
                        if self.budget != nil { self.transferred += Int(end - offset) }
                        let data = try await self.client.previewBytes(self.video, range: offset..<end)
                        try Task.checkCancellation()
                        guard !self.stopped, !request.isCancelled else { return }
                        dataRequest.respond(with: data)
                        offset = end
                        await Task.yield()
                    }
                }
                if !request.isCancelled { request.finishLoading() }
            } catch {
                if !request.isCancelled, !self.stopped { request.finishLoading(with: error) }
            }
        }
        return true
    }
    func resourceLoader(_ resourceLoader: AVAssetResourceLoader, didCancel request: AVAssetResourceLoadingRequest) {
        let key = ObjectIdentifier(request)
        requests.removeValue(forKey: key)?.cancel()
        loading[key] = nil
    }
    func stop() {
        stopped = true
        for task in requests.values { task.cancel() }
        for request in Array(loading.values) where !request.isCancelled {
            request.finishLoading(with: CancellationError())
        }
        requests.removeAll(); loading.removeAll()
    }
}

@MainActor
final class StillPickerSession: Identifiable {
    let id = UUID()
    let video: Video
    let preview: StillPreview

    init(video: Video) {
        self.video = video
        preview = StillPreview(video: video)
    }
}

@MainActor
final class StillPreview: ObservableObject {
    private let video: Video
    let controller = PlaybackController()
    @Published var ready = false
    @Published var working = false
    @Published var seconds = 0.0
    @Published var limit = 300.0
    @Published var problem: String?
    @Published private(set) var stillImage: UIImage?
    private var stillTime: Double?
    private var ticker: Task<Void, Never>?
    private var seekTask: Task<Void, Never>?
    private var pendingTarget: Double?
    private var revision = 0
    private var captureInProgress = false
    private var resuming = false
    private var resumeRequested = false
    private var cachedFrames: [(target: Double, image: UIImage, time: Double)] = []
    private var client: NASClient?
    private var stopped = false
    private var prepared = false

    init(video: Video) { self.video = video }

    func prepare(model: LibraryModel) async {
        guard !stopped, !prepared else { return }
        prepared = true
        do {
            let client = try await model.previewClient(video)
            try Task.checkCancellation()
            guard !stopped else { return }
            self.client = client
            let choice = PlaybackChoice.saved(UserDefaults.standard.string(forKey: PlaybackChoice.defaultsKey))
            controller.start(session: LibraryModel.PlaybackSession(video: video, client: client, choice: choice), model: model, preview: true)
            ticker = Task { [weak self] in
                while !Task.isCancelled {
                    guard let self, !self.stopped else { return }
                    self.controller.tick()
                    self.ready = self.controller.ready && self.controller.duration > 0
                    self.limit = min(300, self.controller.duration > 0 ? self.controller.duration : 300)
                    if !self.working, self.stillImage == nil { self.seconds = min(self.limit, self.controller.position) }
                    if let error = self.controller.problem { self.problem = error; self.ready = false }
                    if self.controller.position >= self.limit { self.controller.pause() }
                    do { try await Task.sleep(nanoseconds: 100_000_000) } catch { return }
                }
            }
        } catch {
            if !stopped, !Task.isCancelled { problem = error.localizedDescription }
        }
    }
    func skip(_ delta: Double) {
        guard ready, !captureInProgress, !resuming, !stopped else { return }
        controller.pause()
        seconds = min(max(0, limit - 0.05), max(0, seconds + delta))
        pendingTarget = seconds
        revision += 1
        working = true; problem = nil
        // Keep focusable controls alive. One worker serves only the latest target;
        // repeated remote presses never create overlapping decoder seeks.
        guard seekTask == nil else { return }
        seekTask = Task { @MainActor in
            defer { working = false; seekTask = nil }
            while let target = pendingTarget, !stopped, !Task.isCancelled {
                let requestRevision = revision
                do {
                    try await Task.sleep(nanoseconds: 350_000_000)
                    guard requestRevision == revision else { continue }
                    pendingTarget = nil
                    let frame: (UIImage, Double)
                    if let cached = cachedFrames.first(where: { abs($0.target - target) < 0.01 }) {
                        frame = (cached.image, cached.time)
                    } else {
                        let serial = controller.previewFrameSerial
                        // AVAssetImageGenerator can fetch the target directly. Do not
                        // seek the playback decoder and decode the same GOP twice.
                        if controller.engine != .apple { controller.seek(to: target) }
                        while controller.seeking {
                            try Task.checkCancellation()
                            try await Task.sleep(nanoseconds: 50_000_000)
                        }
                        try Task.checkCancellation()
                        if let error = controller.problem { throw AppError.message(error) }
                        // Discard superseded requests before expensive image conversion.
                        guard requestRevision == revision else { continue }
                        frame = try await controller.previewFrame(after: serial, near: target, isCurrent: { self.revision == requestRevision })
                        cachedFrames.append((target, frame.0, frame.1))
                        if cachedFrames.count > 12 { cachedFrames.removeFirst() }
                    }
                    guard !stopped, requestRevision == revision else { continue }
                    stillImage = frame.0; stillTime = frame.1; seconds = frame.1
                    controller.pause()
                } catch {
                    guard !stopped, !Task.isCancelled else { return }
                    guard requestRevision == revision else { continue }
                    // Retain the visible previous picture, but forbid saving it
                    // as the requested frame after an unsuccessful seek.
                    stillTime = nil
                    problem = "Vorschaubild konnte nicht geladen werden: \(error.localizedDescription)"
                }
            }
        }
    }
    func toggle() {
        guard ready, !stopped else { return }
        // A pause request must never be ignored while a frame/seek is loading.
        if controller.playing || working {
            resumeRequested = false
            controller.pause()
            return
        }
        let target = seconds >= limit - 0.05 ? 0 : seconds
        stillImage = nil; stillTime = nil; problem = nil
        // Cache hits do not move the decoder. Reposition once before resuming.
        if abs(controller.position - target) > 0.25 {
            working = true; resuming = true; resumeRequested = true
            controller.seek(to: target)
            seekTask = Task { @MainActor in
                defer { working = false; resuming = false; resumeRequested = false; seekTask = nil }
                while controller.seeking, !stopped, !Task.isCancelled {
                    do { try await Task.sleep(nanoseconds: 50_000_000) } catch { return }
                }
                guard !stopped, !Task.isCancelled else { return }
                if let error = controller.problem { problem = error; return }
                guard resumeRequested else { controller.pause(); return }
                controller.toggle()
            }
        } else { controller.toggle() }
    }
    func capture() async throws -> (Data, Double) {
        guard ready, !working, !stopped, problem == nil, let client else { throw AppError.message("Die Vorschau ist noch nicht bereit.") }
        working = true; captureInProgress = true; controller.pause()
        defer { working = false; captureInProgress = false }
        let frame: (UIImage, Double)
        if let stillImage, let stillTime { frame = (stillImage, stillTime) }
        else { frame = try await controller.previewFrame() }
        try Task.checkCancellation()
        guard !stopped else { throw CancellationError() }
        stillImage = frame.0; stillTime = frame.1; seconds = frame.1
        try await client.validatePreview(video)
        try Task.checkCancellation()
        guard !stopped else { throw CancellationError() }
        guard let data = frame.0.jpegData(compressionQuality: 0.9) else { throw AppError.message("Standbild konnte nicht erzeugt werden.") }
        return (data, frame.1)
    }
    func stop() {
        guard !stopped else { return }
        stopped = true; ready = false; resumeRequested = false
        ticker?.cancel(); ticker = nil; seekTask?.cancel(); seekTask = nil
        _ = controller.stop()
        pendingTarget = nil; cachedFrames.removeAll()
        stillImage = nil; stillTime = nil; client = nil
    }
}

@MainActor
struct StillPicker: View {
    @EnvironmentObject var model: LibraryModel
    @Environment(\.dismiss) private var dismiss
    let session: StillPickerSession
    @ObservedObject private var preview: StillPreview
    private var video: Video { session.video }
    let choose: (Data, Double) -> Void
    @FocusState private var focused: Control?
    @State private var scrubTarget: Double?
    private enum Control: Hashable { case backward, play, forward, timeline, cancel, accept }
    private var canAccept: Bool { preview.ready && !preview.working && preview.problem == nil }

    init(session: StillPickerSession, choose: @escaping (Data, Double) -> Void) {
        self.session = session
        _preview = ObservedObject(wrappedValue: session.preview)
        self.choose = choose
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Standbild auswählen").font(.largeTitle)
            Text("Die ersten 5 Minuten · \(video.displayTitle)").foregroundStyle(.secondary)
            Text(video.path).font(.system(size: 18)).foregroundStyle(.secondary).lineLimit(2)
            // A presentation-only layer keeps native transport controls from seeking past 300 s.
            // Reserve the preview size before a decoded still exists. UIView has
            // no intrinsic video size; a maximum height alone can collapse to 10 pt.
            GeometryReader { geometry in
                let width = min(geometry.size.width, geometry.size.height * 16 / 9)
                let height = width * 9 / 16
                ZStack {
                    Color.black
                    StillPlaybackSurface(controller: preview.controller)
                        .id(session.id)
                        .frame(width: width, height: height)
                    if let image = preview.stillImage {
                        Image(uiImage: image).resizable().scaledToFit()
                            .frame(width: width, height: height)
                    }
                }
                .frame(width: width, height: height)
            }
            .frame(height: 490)
            .allowsHitTesting(false)
            if !preview.ready, preview.problem == nil { ProgressView("Videovorschau laden …") }
            Text(String(format: "%.1f / %.1f Sekunden", preview.seconds, preview.limit)).monospacedDigit()
            if let problem = preview.problem { Text(problem).foregroundStyle(.orange).font(.system(size: 21)).lineLimit(3) }
            Button {
                let target = scrubTarget ?? preview.seconds
                scrubTarget = nil
                preview.skip(target - preview.seconds)
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    if let target = scrubTarget {
                        Text(String(format: "Ziel %.1f s · OK bestätigen", target))
                            .font(.system(size: 20)).monospacedDigit()
                    }
                    ProgressView(value: min(scrubTarget ?? preview.seconds, preview.limit), total: max(1, preview.limit))
                        .tint(.cyan)
                }.frame(maxWidth: .infinity).padding(.vertical, 12)
            }
            .accessibilityLabel("Zeitlinie · Links und Rechts: 30 Sekunden · OK bestätigen")
            .focused($focused, equals: .timeline)
            .disabled(!preview.ready)
            .onMoveCommand { direction in
                if direction == .left || direction == .right {
                    preview.controller.pause()
                    scrubTarget = min(max(0, preview.limit - 0.05), max(0,
                        (scrubTarget ?? preview.seconds) + (direction == .left ? -30 : 30)))
                } else { scrubTarget = nil; focused = .play }
            }
            HStack(spacing: 30) {
                Spacer()
                TransportJumpButton(forward: false) { preview.skip($0) }
                    .focused($focused, equals: .backward)
                    .onMoveCommand { move(from: .backward, direction: $0) }
                Button { scrubTarget = nil; preview.toggle() } label: {
                    Image(systemName: preview.controller.playing ? "pause.fill" : "play.fill")
                        .font(.system(size: 36, weight: .semibold)).frame(width: 80, height: 65)
                }
                .accessibilityLabel(preview.controller.playing ? "Pause" : "Abspielen")
                .focused($focused, equals: .play)
                    .onMoveCommand { move(from: .play, direction: $0) }
                TransportJumpButton(forward: true) { preview.skip($0) }
                    .focused($focused, equals: .forward)
                    .onMoveCommand { move(from: .forward, direction: $0) }
                Spacer()
            }.disabled(!preview.ready)
            HStack {
                Button("Abbrechen") { preview.stop(); dismiss() }
                    .focused($focused, equals: .cancel)
                    .onMoveCommand { move(from: .cancel, direction: $0) }
                Spacer()
                if preview.working { Text("Position wird geladen …").font(.system(size: 19)).foregroundStyle(.secondary) }
                Button("Dieses Bild übernehmen") {
                    Task {
                        do {
                            let result = try await preview.capture()
                            preview.stop(); choose(result.0, result.1)
                        } catch { preview.problem = error.localizedDescription }
                    }
                }.tint(.cyan).disabled(!canAccept)
                    .focused($focused, equals: .accept)
                    .onMoveCommand { move(from: .accept, direction: $0) }
            }
            Text("Einmal: 10 s · Schnell zweimal: 60 s · Zeitlinie: 30 s. Die Vorschau bleibt nach Sprüngen pausiert; die Anzeige nennt die tatsächliche Bildzeit. FFmpeg-Vorschau ohne Ton. Das Bild wird erst mit Speichern im Editor auf dem NAS gesichert.")
                .font(.system(size: 19)).foregroundStyle(.secondary)
        }.padding(50)
        .onChange(of: canAccept) { if !canAccept && focused == .accept { focused = .cancel } }
        .task(id: session.id) { await preview.prepare(model: model) }
        .onChange(of: preview.ready) { if preview.ready { focused = .play } }
        .onPlayPauseCommand { if preview.ready { scrubTarget = nil; preview.toggle() } }
        .onChange(of: focused) { if focused != .timeline { scrubTarget = nil } }
        .onExitCommand { preview.stop(); dismiss() }
        .onDisappear { preview.stop() }
    }
    private func move(from control: Control, direction: MoveCommandDirection) {
            // Explicit routes cross the empty space between centered transport
            // controls and the two actions at the outer edges of the dialog.
            switch (control, direction) {
            case (.backward, .down), (.play, .down): focused = .cancel
            case (.forward, .down): focused = canAccept ? .accept : .cancel
            case (.backward, .up), (.play, .up), (.forward, .up): focused = .timeline
            case (.cancel, .up): if preview.ready { focused = .backward }
            case (.accept, .up): if preview.ready { focused = .forward }
            case (.cancel, .right): if canAccept { focused = .accept }
            case (.accept, .left): focused = .cancel
            case (.backward, .right), (.forward, .left): focused = .play
            case (.play, .left): focused = .backward
            case (.play, .right): focused = .forward
            default: break
            }
        }
}

private final class PreviewLayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
}
private struct PreviewSurface: UIViewRepresentable {
    let player: AVPlayer
    func makeUIView(context: Context) -> UIView {
        let view = PreviewLayerView()
        (view.layer as? AVPlayerLayer)?.videoGravity = .resizeAspect
        (view.layer as? AVPlayerLayer)?.player = player
        return view
    }
    func updateUIView(_ uiView: UIView, context: Context) { (uiView.layer as? AVPlayerLayer)?.player = player }
    static func dismantleUIView(_ uiView: UIView, coordinator: ()) { (uiView.layer as? AVPlayerLayer)?.player = nil }
}

@MainActor
private struct StillPlaybackSurface: View {
    @ObservedObject var controller: PlaybackController
    var body: some View {
        ZStack(alignment: .topTrailing) {
            if controller.engine == .apple {
                PreviewSurface(player: controller.apple)
            } else if let video = controller.videoView {
                FFmpegPlaybackSurface(video: video)
            }
            Text(controller.engine.label).font(.system(size: 18)).padding(10).background(.black.opacity(0.6))
        }
    }
}
