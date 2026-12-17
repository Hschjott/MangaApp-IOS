import SwiftUI

struct ContentView: View {
    @StateObject private var repos = RepoStore()
    @StateObject private var library = LibraryStore.shared
    @StateObject private var updater = AutoUpdater.shared

    var body: some View {
        TabView {
            LibraryView()
                .tabItem { Label("Library", systemImage: "books.vertical.fill") }
            SearchView()
                .tabItem { Label("Search", systemImage: "magnifyingglass") }
            BrowseView()
                .tabItem { Label("Browse", systemImage: "globe") }
            HistoryView()
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
            RepositoriesView()
                .tabItem { Label("Sources", systemImage: "server.rack") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gear") }
        }
        .environmentObject(repos)
        .environmentObject(library)
        .environmentObject(updater)
        .onAppear {
            updater.start()
            Task { await repos.syncAll() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScene.didEnterBackgroundNotification)) { _ in
            updater.appDidEnterBackground()
        }
    }
}
