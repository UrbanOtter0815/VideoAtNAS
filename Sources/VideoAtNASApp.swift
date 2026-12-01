import SwiftUI

@main
@MainActor
struct VideoAtNASApp: App {
    @StateObject private var model = LibraryModel()
    var body: some Scene {
        WindowGroup {
            LibraryView().environmentObject(model).preferredColorScheme(.dark)
                .task { await model.restore() }
        }
    }
}
