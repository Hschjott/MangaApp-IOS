import SwiftUI

struct MangaDetailView: View {
    let manga: Manga
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var repos: RepoStore
    @State private var chapters: [Chapter] = []
    @State private var inLibrary: Bool
    @State private var isFav: Bool
    @StateObject private var downloads = DownloadManager.shared

    init(manga: Manga) {
        self.manga = manga
        _inLibrary = State(initialValue: LibraryStore.shared.contains(manga))
        _isFav = State(initialValue: LibraryStore.shared.isFavorite(manga))
    }

    var body: some View {
        List {
            Section {
                HStack(alignment: .top, spacing: 14) {
                    MangaCover(url: manga.coverURL, width: 110)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(manga.title).font(.title2.bold())
                        Text(manga.author).font(.subheadline).foregroundStyle(.secondary)
                        Text(manga.status).font(.caption).padding(4).background(.secondary.opacity(0.2), in: .capsule)
                        Text(manga.description).font(.body).lineLimit(6)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                if chapters.isEmpty { ProgressView().padding() }
                ForEach(chapters.sorted(by: { $0.number > $1.number })) { ch in
                    HStack {
                        NavigationLink(ch.title.isEmpty ? "Chapter \(ch.number)" : ch.title) {
                            ReaderView(manga: manga, chapter: ch)
                        }
                        DownloadButton(manga: manga, chapter: ch)
                    }
                }
            } header: {
                HStack {
                    Text("Chapters")
                    Spacer()
                    if !chapters.isEmpty {
                        Button("Download all", systemImage: "arrow.down.on.square") {
                            downloads.enqueueAll(manga: manga, chapters: chapters)
                        }
                        .font(.caption)
                    }
                }
            }
        }
        .navigationTitle(manga.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(isFav ? "Favorited" : "Favorite",
                       systemImage: isFav ? "heart.fill" : "heart") {
                    if !inLibrary { library.add(manga); inLibrary = true }
                    library.toggleFavorite(manga)
                    isFav.toggle()
                }
                .tint(isFav ? .red : .accentColor)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(inLibrary ? "In Library" : "Add to Library",
                       systemImage: inLibrary ? "bookmark.fill" : "bookmark") {
                    if inLibrary { library.remove(manga) } else { library.add(manga) }
                    inLibrary.toggle()
                }
                .tint(inLibrary ? .yellow : .accentColor)
            }
        }
        .task { await loadChapters() }
        .onAppear { isFav = library.isFavorite(manga) }
    }

    private func loadChapters() async {
        guard let source = repos.sources.first(where: { $0.id == manga.sourceID }) else { return }
        chapters = (try? await APIClient.shared.chapters(source, id: manga.id)) ?? []
    }
}

struct MangaCover: View {
    let url: URL?
    var width: CGFloat = 110
    @State private var image: UIImage?

    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(.secondary.opacity(0.2))
            .frame(width: width, height: width * 4/3)
            .overlay {
                if let image { Image(uiImage: image).resizable().scaledToFill().clipShape(RoundedRectangle(cornerRadius: 10)) }
            }
            .task { if let url { image = await ImageCache.shared.image(for: url) } }
    }
}
