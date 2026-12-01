import SwiftUI
import AVFoundation
import KSPlayer

struct PlaybackTrack: Identifiable {
    let id: Int
    let name: String
}

/// One set of controls for two engines. A session freezes the user's choice;
/// automatic fallback is permitted only before actual playback has begun.
@MainActor
final class PlaybackController: NSObject, ObservableObject, MediaPlayerDelegate {
    @Published private(set) var engine: PlaybackChoice = .apple
    @Published private(set) var ready = false
    @Published private(set) var buffering = true
    @Published private(set) var seeking = false
    @Published private(set) var playing = false
    @Published private(set) var position = 0.0
    @Published private(set) var duration = 0.0
    @Published private(set) var completed = false
    @Published private(set) var problem: String?
    @Published private(set) var notice: String?
    @Published private(set) var audioTracks: [PlaybackTrack] = []
    @Published private(set) var subtitles: [PlaybackTrack] = []
    @Published private(set) var subtitleText = ""
    @Published private(set) var subtitleImage: UIImage?
    @Published private(set) var videoView: UIView?
    let apple = AVPlayer()
    private var ffmpeg: KSMEPlayer?
    private var ffOptions: NASFFmpegOptions?
    private var loader: PreviewRangeLoader?
    private var asset: AVURLAsset?
    private var statusObservation: NSKeyValueObservation?
    private var timeObservation: NSKeyValueObservation?
    private var notifications: [NSObjectProtocol] = []
    private var appleAudio: AVMediaSelectionGroup?
    private var appleSubtitle: AVMediaSelectionGroup?
    private var ffAudio: [any MediaPlayerTrack] = []
    private var ffSubtitle: [any SubtitleInfo] = []
    private var selectedSubtitle: (any SubtitleInfo)?
    private var session: LibraryModel.PlaybackSession?
    private weak var model: LibraryModel?
    private var startTask: Task<Void, Never>?
    private var watchdog: Task<Void, Never>?
    private var seekWatchdog: Task<Void, Never>?
    private var stopped = false
    private var started = false
    private var generation = UUID()
    private var resumePosition = 0.0
    private var wantsPlay = true
    private var previewMode = false
    private var imageGenerator: AVAssetImageGenerator?

    func start(session: LibraryModel.PlaybackSession, model: LibraryModel, preview: Bool = false) {
        guard self.session == nil else { return }
        self.session = session; self.model = model
        previewMode = preview
        wantsPlay = !preview
        resumePosition = preview ? 0 : max(0, session.video.resume.isFinite ? session.video.resume : 0)
        engine = session.choice.firstEngine(path: session.video.path)
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { problem = "Audioausgabe konnte nicht vorbereitet werden: \(error.localizedDescription)"; buffering = false; return }
        startTask = Task { await prepare() }
    }
    private func prepare() async {
        guard !stopped, let session else { return }
        do {
            try Task.checkCancellation()
            if engine == .ffmpeg {
                let options = NASFFmpegOptions(video: session.video, client: session.client, preview: previewMode)
                if previewMode {
                    options.isAccurateSeek = false
                    options.audioDisable = true
                    // Still selection needs one decoded frame, not seconds of
                    // buffered movie playback after each position change.
                    options.preferredForwardBufferDuration = 0.25
                    options.maxBufferDuration = 2
                }
                // Keep decoder identities distinct across files and openings,
                // including equal filenames in different NAS directories.
                let url = URL(fileURLWithPath: "/nas/\(generation.uuidString)")
                    .appendingPathComponent(session.video.path)
                let player = KSMEPlayer(url: url, options: options)
                ffOptions = options; ffmpeg = player
                player.delegate = self
                player.contentMode = .scaleAspectFit
                videoView = player.view
                player.prepareToPlay()
                armWatchdog()
                return
            }
            let loader = PreviewRangeLoader(video: session.video, client: session.client, budget: previewMode ? 256 * 1_024 * 1_024 : nil)
            self.loader = loader
            let asset = loader.asset(); self.asset = asset
            armWatchdog()
            guard try await asset.load(.isPlayable) else { throw AppError.message("Apple unterstützt dieses Video nicht.") }
            // AVPlayer can report playable even when a contained audio track
            // cannot be decoded. Do not silently lose audio in automatic mode.
            let tracks = try await asset.loadTracks(withMediaType: .audio)
            for track in tracks {
                if try await track.load(.isDecodable) == false {
                    throw AppError.message("Apple unterstützt eine enthaltene Tonspur nicht.")
                }
            }
            let duration = try await asset.load(.duration).seconds
            try Task.checkCancellation()
            guard !stopped, engine == .apple else { return }
            self.duration = duration.isFinite ? max(0, duration) : 0
            if previewMode, self.duration <= 0 { throw AppError.message("Keine gültige Videolaufzeit für die Vorschau gefunden.") }
            if !previewMode { await model?.inspectAudio(asset: asset, video: session.video) }
            try Task.checkCancellation()
            guard !stopped, engine == .apple else { return }
            appleAudio = try await asset.loadMediaSelectionGroup(for: .audible)
            appleSubtitle = try await asset.loadMediaSelectionGroup(for: .legible)
            try Task.checkCancellation()
            audioTracks = appleAudio?.options.enumerated().map { PlaybackTrack(id: $0.offset, name: $0.element.displayName) } ?? []
            subtitles = appleSubtitle?.options.enumerated().map { PlaybackTrack(id: $0.offset, name: $0.element.displayName) } ?? []
            let item = AVPlayerItem(asset: asset)
            item.preferredForwardBufferDuration = previewMode ? 3 : 15
            if previewMode { item.forwardPlaybackEndTime = CMTime(seconds: min(300, self.duration), preferredTimescale: 600) }
            item.canUseNetworkResourcesForLiveStreamingWhilePaused = false
            let token = generation
            statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
                Task { @MainActor [weak self] in
                    guard let self, !self.stopped, self.generation == token else { return }
                    if item.status == .failed { self.failed(item.error?.localizedDescription ?? "Apple-Wiedergabe fehlgeschlagen.") }
                    else if item.status == .readyToPlay { self.appleReady() }
                }
            }
            timeObservation = apple.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
                let status = player.timeControlStatus
                Task { @MainActor [weak self] in
                    guard let self, !self.stopped, self.generation == token else { return }
                    if status == .playing { self.started = true }
                    self.buffering = status == .waitingToPlayAtSpecifiedRate
                }
            }
            for name in [Notification.Name.AVPlayerItemDidPlayToEndTime, .AVPlayerItemFailedToPlayToEndTime] {
                notifications.append(NotificationCenter.default.addObserver(forName: name, object: item, queue: .main) { [weak self] notification in
                    Task { @MainActor [weak self] in
                        guard let self, !self.stopped, self.generation == token else { return }
                        if notification.name == .AVPlayerItemDidPlayToEndTime { self.completed = true; self.playing = false }
                        else { self.failed(item.error?.localizedDescription ?? "Wiedergabe unterbrochen. Bitte NAS-Verbindung prüfen.") }
                    }
                })
            }
            apple.replaceCurrentItem(with: item)
        } catch {
            guard !stopped, !Task.isCancelled else { return }
            failed(error.localizedDescription)
        }
    }
    private func armWatchdog() {
        watchdog?.cancel()
        let token = generation
        watchdog = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 45_000_000_000) } catch { return }
            guard let self, !self.stopped, self.generation == token, !self.started else { return }
            guard !(self.previewMode && self.ready) else { return }
            self.failed("Der Player konnte das Video innerhalb von 45 Sekunden nicht starten.")
        }
    }
    private func appleReady() {
        guard !ready, !seeking else { return }
        ready = true
        finishPreparation()
    }
    private func finishPreparation() {
        guard !stopped else { return }
        // Standbild starts paused by design. Readiness, not active playback,
        // completes startup; seeking has a separate watchdog.
        if previewMode { watchdog?.cancel(); watchdog = nil }
        if !previewMode, let model, let video = session?.video,
           let index = model.videos.firstIndex(where: { $0.id == video.id }), duration > 0 {
            model.videos[index].duration = duration
        }
        report()
        if resumePosition > 0, duration > 0 {
            seek(to: min(resumePosition, max(0, duration - 1)))
        } else { setPlaying(wantsPlay); buffering = false }
    }
    private func failed(_ message: String) {
        guard !stopped, problem == nil else { return }
        if session?.choice.mayFallback(engine: engine, started: started) == true {
            notice = "Apple konnte den Film nicht öffnen. FFmpeg wird verwendet."
            startTask?.cancel()
            releaseEngine()
            engine = .ffmpeg; ready = false; seeking = false; buffering = true
            startTask = Task { await prepare() }
        } else {
            problem = message; playing = false; ready = false; buffering = false
            report(error: message)
            releaseEngine()
        }
    }
    private func report(error: String? = nil) {
        guard !previewMode, let session else { return }
        let message = "Player: \(engine.label) · Einstellung: \(session.choice.label)\nDatei: \(session.video.path)\nSMB-Bereichszugriff · maximal 256 KiB pro Lesezugriff\n" + (error.map { "Fehler: " + $0 } ?? "Tonspuren: \(audioTracks.count) · Untertitelspuren: \(subtitles.count)")
        if engine == .ffmpeg || error != nil { model?.playbackReport = message }
        else { model?.playbackReport = message + "\n\n" + (model?.playbackReport ?? "") }
    }
    func tick() {
        guard !stopped, ready else { return }
        let time = engine == .apple ? apple.currentTime().seconds : ffmpeg?.currentPlaybackTime ?? 0
        if !seeking, time.isFinite { position = max(0, time) }
        if engine == .ffmpeg, let player = ffmpeg {
            if player.isPlaying, player.loadState == .playable { started = true }
            buffering = player.loadState == .loading
            if let subtitle = selectedSubtitle {
                let parts = subtitle.search(for: position - subtitle.delay)
                subtitleText = parts.compactMap { $0.text?.string }.joined(separator: "\n")
                subtitleImage = parts.compactMap(\.image).first
            }
        }
        if started { watchdog?.cancel(); watchdog = nil }
    }
    func pause() { wantsPlay = false; setPlaying(false) }
    func toggle() { guard ready, !seeking, !stopped else { return }; wantsPlay.toggle(); setPlaying(wantsPlay) }
    private func setPlaying(_ value: Bool) {
        playing = value
        if engine == .apple { value ? apple.play() : apple.pause() }
        else if let player = ffmpeg { value ? player.play() : player.pause() }
    }
    func skip(_ delta: Double) { seek(to: position + delta) }
    func seek(to value: Double) {
        // Standbild navigation always cancels playback intent, including a
        // rejected or overlapping seek. Only an explicit Play may resume it.
        if previewMode, !stopped { pause() }
        guard ready, !seeking, !stopped, value.isFinite, duration > 0 else { return }
        if engine == .ffmpeg, ffmpeg?.seekable != true { return }
        let target = min(max(0, value), max(0, duration - 0.1))
        seeking = true
        setPlaying(false)
        let token = generation
        seekWatchdog?.cancel()
        seekWatchdog = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 35_000_000_000) } catch { return }
            guard let self, !self.stopped, self.generation == token, self.seeking else { return }
            self.seeking = false
            self.failed("Positionswechsel dauert zu lange. Bitte NAS-Verbindung prüfen und den Film erneut öffnen.")
        }
        let completion: (Bool) -> Void = { [weak self] success in
            Task { @MainActor [weak self] in
                guard let self, !self.stopped, self.generation == token else { return }
                self.seekWatchdog?.cancel(); self.seekWatchdog = nil
                self.seeking = false
                if success {
                    self.position = target
                    if self.previewMode { self.pause() }
                    else { self.setPlaying(self.wantsPlay) }
                }
                else { self.failed("Positionswechsel fehlgeschlagen. Bitte den Film erneut öffnen.") }
            }
        }
        if engine == .apple {
            apple.seek(to: CMTime(seconds: target, preferredTimescale: 600), toleranceBefore: CMTime(seconds: 0.5, preferredTimescale: 600), toleranceAfter: CMTime(seconds: 0.5, preferredTimescale: 600), completionHandler: completion)
        } else {
            // Clear BEFORE seeking. Clearing at completion can erase the first
            // newly decoded frame while the paused decoder waits for consumption.
            if previewMode { ffmpeg?.videoOutput?.flush() }
            ffmpeg?.seek(time: target, completion: completion)
        }
    }
    func selectAudio(_ id: Int) {
        if engine == .apple, let group = appleAudio, group.options.indices.contains(id) { apple.currentItem?.select(group.options[id], in: group) }
        else if ffAudio.indices.contains(id) { ffmpeg?.select(track: ffAudio[id]) }
    }
    func selectSubtitle(_ id: Int?) {
        if engine == .apple, let group = appleSubtitle {
            apple.currentItem?.select(id.flatMap { group.options.indices.contains($0) ? group.options[$0] : nil }, in: group)
        } else {
            selectedSubtitle?.isEnabled = false
            selectedSubtitle = id.flatMap { ffSubtitle.indices.contains($0) ? ffSubtitle[$0] : nil }
            selectedSubtitle?.isEnabled = true
            subtitleText = ""; subtitleImage = nil
        }
    }
    func stop() -> Double {
        guard !stopped else { return completed ? 0 : position }
        tick(); stopped = true
        startTask?.cancel(); startTask = nil
        releaseEngine()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        return completed ? 0 : (started ? position : resumePosition)
    }
    private func releaseEngine() {
        generation = UUID()
        watchdog?.cancel(); watchdog = nil
        seekWatchdog?.cancel(); seekWatchdog = nil
        statusObservation?.invalidate(); statusObservation = nil
        timeObservation?.invalidate(); timeObservation = nil
        notifications.forEach { NotificationCenter.default.removeObserver($0) }; notifications.removeAll()
        apple.pause(); apple.currentItem?.cancelPendingSeeks(); apple.replaceCurrentItem(with: nil)
        imageGenerator?.cancelAllCGImageGeneration(); imageGenerator = nil
        asset?.cancelLoading(); asset = nil; loader?.stop(); loader = nil
        selectedSubtitle?.isEnabled = false; selectedSubtitle = nil
        // Detach and blank the old native surface before asynchronous shutdown.
        ffmpeg?.delegate = nil
        videoView?.isHidden = true
        videoView?.removeFromSuperview()
        ffmpeg?.pause()
        ffmpeg?.videoOutput?.flush()
        ffOptions?.io.close() // Unblock any pending reader before shutdown.
        ffmpeg?.shutdown(); ffmpeg = nil; ffOptions = nil
        videoView = nil; ffAudio = []; ffSubtitle = []
        appleAudio = nil; appleSubtitle = nil; audioTracks = []; subtitles = []
        subtitleText = ""; subtitleImage = nil
    }
    /// Returns the decoded image and its presentation timestamp, never a UI screenshot.
    func previewFrame(after serial: UInt64? = nil, near target: Double? = nil, isCurrent: () -> Bool = { true }) async throws -> (UIImage, Double) {
        guard previewMode, ready, !seeking, !stopped else { throw AppError.message("Die Vorschau ist noch nicht bereit.") }
        pause()
        let token = generation
        if engine == .apple, let asset {
            let generator: AVAssetImageGenerator
            if let existing = imageGenerator { generator = existing }
            else {
                generator = AVAssetImageGenerator(asset: asset)
                generator.appliesPreferredTrackTransform = true
                generator.maximumSize = CGSize(width: 1280, height: 720)
                generator.requestedTimeToleranceBefore = CMTime(seconds: 0.5, preferredTimescale: 600)
                generator.requestedTimeToleranceAfter = CMTime(seconds: 0.5, preferredTimescale: 600)
                imageGenerator = generator
            }
            let time = min(max(0, min(300, duration) - 0.05), max(0, target ?? apple.currentTime().seconds))
            let frame = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 600))
            try Task.checkCancellation()
            guard !stopped, generation == token else { throw CancellationError() }
            return (UIImage(cgImage: frame.image), frame.actualTime.seconds)
        }
        guard let player = ffmpeg, let output = player.videoOutput as? MetalPlayView else {
            throw AppError.message("Kein FFmpeg-Videobild verfügbar.")
        }
        // Seek completion can precede decoding. Wait for a fresh rendered frame,
        // not the previous pixel buffer, and retain that frame's actual timestamp.
        let deadline = ProcessInfo.processInfo.systemUptime + 15
        while ProcessInfo.processInfo.systemUptime < deadline {
            try Task.checkCancellation()
            guard !stopped, generation == token, isCurrent() else { throw CancellationError() }
            if let problem { throw AppError.message(problem) }
            let relativeTime = PreviewFrameTime.relative(presentation: output.lastFrameTime.seconds, origin: player.presentationTimeOffset)
            if let time = relativeTime, (serial == nil || output.frameSerial > serial!),
               time >= 0, time < min(300, duration),
               // Fast preview accepts the first fresh decoded keyframe.
               // Its real timestamp is returned, rather than waiting for an exact target.
               isCurrent(),
               let image = await player.thumbnailImageAtCurrentTime() {
                guard !stopped, generation == token else { throw CancellationError() }
                return (UIImage(cgImage: image), time)
            }
            output.readNextFrame()
            // A paused decoder may have several frames ready. Do not throttle
            // frame advancement to 10 fps while searching for the target image.
            try await Task.sleep(nanoseconds: 16_000_000)
        }
        throw AppError.message("Kein neues Videobild erhalten. Bitte eine andere Position wählen.")
    }
    var previewFrameSerial: UInt64? { (ffmpeg?.videoOutput as? MetalPlayView)?.frameSerial }
    // Decoder notifications can originate on worker threads. Always enqueue UI
    // updates and shutdown outside the native delegate callback stack.
    nonisolated func readyToPlay(player: some MediaPlayerProtocol) {
        Task { @MainActor [weak self] in self?.handleReady(player: player) }
    }
    private func handleReady(player: some MediaPlayerProtocol) {
        guard !stopped, player === ffmpeg, !ready else { return }
        duration = player.duration.isFinite ? max(0, player.duration) : 0
        if previewMode, duration <= 0 { failed("Keine gültige Videolaufzeit für die Vorschau gefunden."); return }
        ffAudio = player.tracks(mediaType: .audio)
        ffSubtitle = player.subtitleDataSouce?.infos ?? []
        audioTracks = ffAudio.enumerated().map { PlaybackTrack(id: $0.offset, name: $0.element.name) }
        subtitles = ffSubtitle.enumerated().map { PlaybackTrack(id: $0.offset, name: $0.element.name) }
        ffSubtitle.forEach { $0.isEnabled = false }
        ready = true; buffering = false; finishPreparation()
    }
    nonisolated func changeLoadState(player: some MediaPlayerProtocol) {
        Task { @MainActor [weak self] in
            guard let self, !self.stopped, player === self.ffmpeg else { return }
            self.buffering = player.loadState == .loading
        }
    }
    nonisolated func changeBuffering(player: some MediaPlayerProtocol, progress: Int) {}
    nonisolated func playBack(player: some MediaPlayerProtocol, loopCount: Int) {}
    nonisolated func finish(player: some MediaPlayerProtocol, error: Error?) {
        let message = error?.localizedDescription
        Task { @MainActor [weak self] in
            guard let self, !self.stopped, player === self.ffmpeg else { return }
            if let message { self.failed(message) }
            else { self.completed = true; self.playing = false }
        }
    }
}
