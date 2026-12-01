import SwiftUI
import AVFoundation

@MainActor
struct PlaybackView: View {
    @EnvironmentObject var model: LibraryModel
    @Environment(\.dismiss) private var dismiss
    let session: LibraryModel.PlaybackSession
    @StateObject private var controller = PlaybackController()
    @State private var controlsVisible = true
    @State private var lastInteraction = Date()
    @State private var scrubTarget: Double?
    @State private var optionsPresented = false
    @FocusState private var focused: Control?
    private enum Control: Hashable { case play, timeline, surface, backward, forward, more }
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if controller.engine == .apple {
                ApplePlaybackSurface(player: controller.apple).ignoresSafeArea().allowsHitTesting(false)
            } else if let view = controller.videoView {
                FFmpegPlaybackSurface(video: view).ignoresSafeArea().allowsHitTesting(false)
            }
            if !controlsVisible {
                Color.clear.contentShape(Rectangle()).focusable().focused($focused, equals: .surface)
                    .onTapGesture { reveal() }
                    .onMoveCommand { _ in reveal() }
            }
            VStack {
                Spacer()
                if let image = controller.subtitleImage {
                    Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: 1300, maxHeight: 280)
                }
                if !controller.subtitleText.isEmpty {
                    Text(controller.subtitleText).font(.system(size: 34, weight: .medium))
                        .multilineTextAlignment(.center).foregroundStyle(.white)
                        .padding(10).background(.black.opacity(0.65)).padding(.horizontal, 120)
                }
            }.padding(.bottom, controlsVisible ? 330 : 65).allowsHitTesting(false)
            if controller.buffering || controller.seeking {
                ProgressView(controller.seeking ? "Position laden …" : "Video laden …")
                    .padding(28).background(.black.opacity(0.8)).clipShape(RoundedRectangle(cornerRadius: 16))
            }
            if let problem = controller.problem {
                VStack(spacing: 24) {
                    Text("Wiedergabe nicht möglich").font(.title)
                    Text(problem).multilineTextAlignment(.center)
                    Text("Player: \(controller.engine.label)").foregroundStyle(.secondary)
                    Button("Schließen") { dismiss() }.focused($focused, equals: .play)
                }.padding(50).frame(maxWidth: 1050).background(.black.opacity(0.95))
            } else if controlsVisible {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text(session.video.displayTitle).font(.title2.bold()).lineLimit(1)
                        Spacer()
                        Text(controller.engine.label).font(.system(size: 21)).padding(8).background(.white.opacity(0.12)).clipShape(Capsule())
                    }
                    Spacer()
                    if let notice = controller.notice { Text(notice).font(.system(size: 21)).foregroundStyle(.secondary) }
                    HStack {
                        Text(clock(scrubTarget ?? controller.position))
                        Spacer()
                        Text(clock(controller.duration))
                    }.monospacedDigit().font(.system(size: 22))
                    Button {
                        interact()
                        if let target = scrubTarget { controller.seek(to: target); scrubTarget = nil }
                        else { scrubTarget = controller.position }
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            if let target = scrubTarget {
                                Text("Ziel " + clock(target) + " · OK bestätigen").font(.system(size: 20))
                            }
                            ProgressView(value: min(scrubTarget ?? controller.position, max(1, controller.duration)), total: max(1, controller.duration)).tint(.cyan)
                        }.frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .accessibilityLabel("Zeitlinie · Links und Rechts: 30 Sekunden")
                    .focused($focused, equals: .timeline)
                    .disabled(!controller.ready || controller.seeking)
                    .onMoveCommand { direction in
                        interact()
                        if direction == .left || direction == .right {
                            let step = direction == .left ? -30.0 : 30.0
                            scrubTarget = min(max(0, (scrubTarget ?? controller.position) + step), max(0, controller.duration - 0.1))
                        } else { scrubTarget = nil; focused = .play }
                    }
                    HStack(spacing: 30) {
                        Spacer()
                        TransportJumpButton(forward: false, onInteraction: interact) { interact(); controller.skip($0) }
                            .focused($focused, equals: .backward)
                            .disabled(!controller.ready || controller.seeking)
                        Button { interact(); controller.toggle() } label: {
                            Image(systemName: controller.playing ? "pause.fill" : "play.fill")
                                .font(.system(size: 36)).frame(width: 80, height: 65)
                        }.focused($focused, equals: .play)
                            .accessibilityLabel(controller.playing ? "Pause" : "Abspielen")
                            .disabled(!controller.ready || controller.seeking)
                        TransportJumpButton(forward: true, onInteraction: interact) { interact(); controller.skip($0) }
                            .focused($focused, equals: .forward)
                            .disabled(!controller.ready || controller.seeking)
                        Spacer()
                        Button { interact(); optionsPresented = true } label: {
                            Image(systemName: "ellipsis").font(.system(size: 30))
                        }
                        .focused($focused, equals: .more)
                        .accessibilityLabel("Weitere Funktionen")
                    }
                    Text(focused == .timeline ? "Links / Rechts: 30 s · Ziel wählen · OK: springen · Auf / Ab: abbrechen" : "Play/Pause: Wiedergabe steuern · Zurück: Bedienelemente ausblenden / Film schließen")
                        .font(.system(size: 18)).foregroundStyle(.secondary)
                }
                .padding(55)
                .background(LinearGradient(colors: [.black.opacity(0.75), .clear, .black.opacity(0.95)], startPoint: .top, endPoint: .bottom))
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $optionsPresented, onDismiss: {
            interact()
            if controlsVisible { focused = .more }
        }) {
            VStack(alignment: .leading, spacing: 24) {
                Text("Wiedergabeoptionen").font(.largeTitle)
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Tonspur").font(.title2)
                        ForEach(controller.audioTracks) { track in
                            Button(track.name) { interact(); controller.selectAudio(track.id) }
                                .disabled(controller.seeking)
                        }
                        if controller.audioTracks.isEmpty { Text("Keine Tonspur verfügbar").foregroundStyle(.secondary) }
                        Divider()
                        Text("Untertitel").font(.title2)
                        Button("Aus") { interact(); controller.selectSubtitle(nil) }
                        ForEach(controller.subtitles) { track in
                            Button(track.name) { interact(); controller.selectSubtitle(track.id) }
                                .disabled(controller.seeking)
                        }
                    }.padding(20)
                }
                HStack {
                    Button("Fertig") { optionsPresented = false }
                    Spacer()
                    Button("Zur Bibliothek") { optionsPresented = false; dismiss() }
                }
            }.padding(55)
            .onExitCommand { optionsPresented = false }
        }
        .task {
            controller.start(session: session, model: model)
            focused = .play
            var ticks = 0
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 250_000_000) } catch { return }
                controller.tick(); ticks += 1
                if controller.completed { dismiss(); return }
                if controller.ready, controller.problem == nil, controlsVisible,
                   !optionsPresented, scrubTarget == nil, Date().timeIntervalSince(lastInteraction) >= 8 {
                    controlsVisible = false; focused = .surface
                }
                if ticks % 120 == 0, controller.ready {
                    await model.rememberPosition(controller.position, video: session.video)
                }
            }
        }
        .onChange(of: focused) { _, new in
            interact()
            if new != .timeline { scrubTarget = nil }
        }
        .onChange(of: controller.ready) { _, ready in if ready { reveal() } }
        .onChange(of: controller.problem) { _, problem in if problem != nil { focused = .play } }
        .onPlayPauseCommand { reveal(); controller.toggle() }
        .onExitCommand {
            if controller.problem != nil { dismiss() }
            else if scrubTarget != nil { scrubTarget = nil }
            else if controlsVisible { controlsVisible = false; focused = .surface }
            else { dismiss() }
        }
        .onDisappear {
            let position = controller.stop()
            Task { await model.rememberPosition(position, video: session.video) }
        }
    }
    private func interact() { lastInteraction = Date() }
    private func reveal() { interact(); controlsVisible = true; focused = .play }
    private func clock(_ value: Double) -> String {
        let seconds = Int(min(359_999, max(0, value.isFinite ? value : 0)))
        return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }
}

private final class AppleLayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
}
private struct ApplePlaybackSurface: UIViewRepresentable {
    let player: AVPlayer
    func makeUIView(context: Context) -> UIView {
        let view = AppleLayerView()
        (view.layer as? AVPlayerLayer)?.videoGravity = .resizeAspect
        (view.layer as? AVPlayerLayer)?.player = player
        return view
    }
    func updateUIView(_ view: UIView, context: Context) { (view.layer as? AVPlayerLayer)?.player = player }
    static func dismantleUIView(_ view: UIView, coordinator: ()) { (view.layer as? AVPlayerLayer)?.player = nil }
}
struct FFmpegPlaybackSurface: UIViewRepresentable {
    let video: UIView
    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        installVideo(in: container)
        return container
    }
    func updateUIView(_ view: UIView, context: Context) { installVideo(in: view) }
    private func installVideo(in container: UIView) {
        guard video.superview !== container else { return }
        container.subviews.forEach { $0.removeFromSuperview() }
        video.removeFromSuperview()
        video.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(video)
        NSLayoutConstraint.activate([
            video.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            video.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            video.topAnchor.constraint(equalTo: container.topAnchor),
            video.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
    }
    static func dismantleUIView(_ view: UIView, coordinator: ()) { view.subviews.forEach { $0.removeFromSuperview() } }
}
