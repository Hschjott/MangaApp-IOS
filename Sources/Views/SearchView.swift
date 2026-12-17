import SwiftUI

struct SearchView: View {
    @StateObject private var store = SearchStore.shared
    @EnvironmentObject var repos: RepoStore
    @State private var showFilters = false

    var body: some View {
        NavigationStack {
            Group {
                if store.query.isEmpty && store.results.isEmpty {
                    recentSearchesView
                } else {
                    MangaGrid(manga: store.results) { manga in
                        MangaDetailView(manga: manga)
                    }
                    .overlay {
                        if !store.isSearching && store.results.isEmpty && !store.query.isEmpty {
                            ContentUnavailableView.search(text: store.query)
                        }
                    }
                }
            }
            .navigationTitle("Search")
            .searchable(text: $store.query, prompt: "Search all sources")
            .onChange(of: store.query) { _, _ in store.search() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Filters", systemImage: filterIcon) { showFilters = true }
                }
                if store.isSearching {
                    ToolbarItem(placement: .topBarLeading) { ProgressView() }
                }
            }
            .sheet(isPresented: $showFilters) {
                FilterSheet()
                    .environmentObject(store)
                    .environmentObject(repos)
            }
        }
    }

    private var filterIcon: String {
        let f = store.filters
        let active = f.sourceID != nil || !f.languages.isEmpty || f.status != nil || f.sort != .relevance
        return active ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle"
    }

    private var recentSearchesView: some View {
        List {
            Section("Recent searches") {
                if store.recentSearches.isEmpty {
                    Text("No recent searches").foregroundStyle(.secondary)
                }
                ForEach(store.recentSearches, id: \.self) { s in
                    Button(s) { store.query = s; store.search() }
                }
                .onDelete { idx in
                    store.recentSearches.remove(atOffsets: idx)
                }
            }
            Section {
                Button("Clear recents", role: .destructive) { store.clearRecents() }
            }
        }
    }
}

struct FilterSheet: View {
    @EnvironmentObject var store: SearchStore
    @EnvironmentObject var repos: RepoStore
    @Environment(\.dismiss) private var dismiss

    private let statuses = ["Ongoing", "Completed", "Hiatus", "Cancelled"]
    private var languages: [String] {
        Array(Set(repos.sources.map(\.language))).sorted()
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Source") {
                    Picker("Source", selection: $store.filters.sourceID) {
                        Text("All sources").tag(String?.none)
                        ForEach(repos.sources) { s in
                            Text(s.name).tag(Optional(s.id))
                        }
                    }
                }

                Section("Language") {
                    ForEach(languages, id: \.self) { lang in
                        Toggle(lang.uppercased(), isOn: binding(lang))
                    }
                }

                Section("Status") {
                    Picker("Status", selection: $store.filters.status) {
                        Text("Any").tag(String?.none)
                        ForEach(statuses, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                }

                Section("Sort") {
                    Picker("Sort by", selection: $store.filters.sort) {
                        ForEach(SearchStore.Filters.Sort.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                }
            }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Reset") { store.filters = .init() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { store.search(); dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func binding(_ lang: String) -> Binding<Bool> {
        Binding(
            get: { store.filters.languages.contains(lang) },
            set: { on in
                if on { store.filters.languages.insert(lang) }
                else { store.filters.languages.remove(lang) }
            }
        )
    }
}
