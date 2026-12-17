import SwiftUI

struct BrowseView: View {
    @EnvironmentObject var repos: RepoStore
    @State private var query = ""
    @State private var results: [Manga] = []
    @State private var selectedSource: Source?

    private var visibleSources: [Source] { repos.sources }

    var body: some View {
        NavigationStack {
            MangaGrid(manga: results) { manga in
                MangaDetailView(manga: manga)
            }
            .navigationTitle("Browse")
            .searchable(text: $query, prompt: "Search manga")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu("Source: \(selectedSource?.name ?? "All")") {
                        Button("All Sources") { selectedSource = nil }
                        ForEach(visibleSources) { s in
                            Button(s.name) { selectedSource = s }
                        }
                    }
                }
            }
            .onChange(of: query) { _, q in Task { await search(q) } }
            .onChange(of: selectedSource) { _, _ in Task { await search(query) } }
            .onAppear { Task { await search("") } }
        }
    }

    private func search(_ q: String) async {
        let sources = selectedSource.map { [$0] } ?? visibleSources
        var out: [Manga] = []
        for s in sources.prefix(4) {
            let r = q.isEmpty
                ? (try? await APIClient.shared.popular(s, page: 1)) ?? []
                : (try? await APIClient.shared.search(s, query: q, page: 1)) ?? []
            out += r
        }
        results = out
    }
}

/// Adaptive cover grid: extra-wide (Duo unfolded, 17 Pro Max) gets 5-6 columns,
/// phones get 3.
struct MangaGrid<Destination: View>: View {
    let manga: [Manga]
    @ViewBuilder let destination: (Manga) -> Destination

    let columns = [GridItem(.adaptive(minimum: 110), spacing: 12)]

    var body: some View {
        GeometryReader { geo in
            let isWide = geo.size.width > 700   // Duo unfolded / iPad
            let adaptive = [GridItem(.adaptive(minimum: isWide ? 150 : 110), spacing: 12)]
            ScrollView {
                LazyVGrid(columns: adaptive, spacing: 16) {
                    ForEach(manga) { m in
                        NavigationLink(destination: destination(m)) {
                            MangaCard(manga: m)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }
        }
    }
}

struct MangaCard: View {
    let manga: Manga
    @State private var cover: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            RoundedRectangle(cornerRadius: 10)
                .aspectRatio(3/4, contentMode: .fit)
                .overlay {
                    if let cover {
                        Image(uiImage: cover).resizable().scaledToFill().clipShape(RoundedRectangle(cornerRadius: 10))
                    } else {
                        ProgressView()
                    }
                }
                .overlay(alignment: .bottom) {
                    Text(manga.title).font(.caption).lineLimit(2)
                        .padding(6).frame(maxWidth: .infinity, alignment: .leading)
                        .background(.ultraThinMaterial, in: .rect(bottomLeadingRadius: 10, bottomTrailingRadius: 10))
                }
        }
        .task {
            if let url = manga.coverURL { cover = await ImageCache.shared.image(for: url) }
        }
    }
}
