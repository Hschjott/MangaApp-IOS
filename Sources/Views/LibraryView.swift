import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var library: LibraryStore
    @StateObject private var history = HistoryStore.shared
    @State private var filter: LibraryStatus? = nil
    @State private var showFavoritesOnly = false
    @State private var query = ""

    private var filtered: [LibraryStore.Entry] {
        library.entries.filter { e in
            (filter == nil || e.status == filter) &&
            (!showFavoritesOnly || e.favorite) &&
            (query.isEmpty || e.manga.title.localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        NavigationStack {
            MangaGrid(manga: filtered.map(\.manga)) { manga in
                MangaDetailView(manga: manga)
            }
            .navigationTitle("Library")
            .searchable(text: $query, prompt: "Filter")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(showFavoritesOnly ? "Favorites" : "All",
                           systemImage: showFavoritesOnly ? "heart.fill" : "heart") {
                        showFavoritesOnly.toggle()
                    }
                    .tint(showFavoritesOnly ? .red : .accentColor)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        DownloadsView()
                    } label: {
                        Image(systemName: "arrow.down.circle")
                            .overlay(alignment: .topTrailing) {
                                let n = DownloadManager.shared.activeCount
                                if n > 0 {
                                    Text("\(n)").font(.caption2.bold())
                                        .padding(3).background(.red, in: .circle).foregroundStyle(.white)
                                        .offset(x: 8, y: -8)
                                }
                            }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Filter") {
                        Button("All") { filter = nil }
                        ForEach(LibraryStatus.allCases, id: \.self) { s in
                            Button(s.rawValue) { filter = s }
                        }
                    }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if !history.continueReading.isEmpty {
                    ContinueReadingStrip(records: Array(history.continueReading.prefix(10)))
                }
            }
            .overlay {
                if library.entries.isEmpty {
                    ContentUnavailableView("No manga yet",
                        systemImage: "books.vertical",
                        description: Text("Add manga from Browse or Search to your library."))
                }
            }
        }
    }
}

/// Horizontal "Continue Reading" rail above the library grid.
struct ContinueReadingStrip: View {
    let records: [HistoryStore.Record]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(records) { rec in
                    if let manga = LibraryStore.shared.entries.first(where: { $0.manga.id == rec.mangaID })?.manga {
                        NavigationLink {
                            ReaderView(manga: manga, chapter: Chapter(id: rec.chapterID, number: 0, title: rec.chapterTitle, url: ""))
                        } label: {
                            ContinueReadingCard(record: rec)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 8)
        .background(.bar)
    }
}

struct ContinueReadingCard: View {
    let record: HistoryStore.Record
    @State private var cover: UIImage?

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 8)
                .fill(.secondary.opacity(0.15))
                .frame(width: 40, height: 56)
                .overlay {
                    if let cover { Image(uiImage: cover).resizable().scaledToFill().clipShape(RoundedRectangle(cornerRadius: 8)) }
                }
            VStack(alignment: .leading, spacing: 3) {
                Text(record.mangaTitle).font(.caption.bold()).lineLimit(1)
                Text(record.chapterTitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                ProgressView(value: Double(record.page + 1), total: Double(record.totalPages)).tint(.accentColor)
            }
            .frame(width: 120)
        }
        .padding(8)
        .background(.thinMaterial, in: .rect(cornerRadius: 12))
        .task { if let url = record.coverURL { cover = await ImageCache.shared.image(for: url) } }
    }
}
