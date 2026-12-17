import SwiftUI

@main
struct MangaApp: App {
    @StateObject private var updater = AutoUpdater.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
