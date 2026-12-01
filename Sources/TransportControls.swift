import SwiftUI

/// One gesture burst becomes one seek: 10 s initially, 60 s on a quick second
/// press, then another 60 s per press. Never submit overlapping decoder seeks.
@MainActor
struct TransportJumpButton: View {
    let forward: Bool
    let action: (Double) -> Void
    let onInteraction: () -> Void

    init(forward: Bool, onInteraction: @escaping () -> Void = {}, action: @escaping (Double) -> Void) {
        self.forward = forward
        self.onInteraction = onInteraction
        self.action = action
    }
    @State private var count = 0
    @State private var pending: Task<Void, Never>?
    @State private var generation = UUID()

    var body: some View {
        Button {
            onInteraction()
            count += 1
            pending?.cancel()
            let token = UUID()
            generation = token
            pending = Task { @MainActor in
                do { try await Task.sleep(nanoseconds: 500_000_000) } catch { return }
                guard generation == token else { return }
                let seconds = count == 1 ? 10.0 : Double(count - 1) * 60
                count = 0; pending = nil
                action(forward ? seconds : -seconds)
            }
        } label: {
            Image(systemName: forward ? "arrow.clockwise" : "arrow.counterclockwise")
                .font(.system(size: 30, weight: .semibold)).frame(width: 62, height: 55)
        }
        .accessibilityLabel(forward ? "Vorwärts" : "Zurück")
        .accessibilityHint("Einmal: 10 Sekunden. Schnell zweimal: insgesamt 60 Sekunden.")
        .overlay(alignment: .top) {
            if count > 0 {
                Text("\(forward ? "+" : "−")\(count == 1 ? 10 : (count - 1) * 60) s")
                    .font(.system(size: 20)).padding(6).background(.black.opacity(0.85))
                    .clipShape(Capsule()).offset(y: -43).allowsHitTesting(false)
            }
        }
        .onDisappear { generation = UUID(); pending?.cancel(); pending = nil; count = 0 }
    }
}
