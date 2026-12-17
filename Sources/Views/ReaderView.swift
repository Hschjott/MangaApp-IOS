import SwiftUI

struct ReaderView: View {
    let manga: Manga
    let chapter: Chapter
    @EnvironmentObject var repos: RepoStore
    @Environment(\.dismiss) private var dismiss
    @State private var pages: [URL] = []
    @State private var currentPage = 0
    @State private var showUI = true
    @StateObject private var history = HistoryStore.shared

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if pages.isEmpty {
                ProgressView().tint(.white)
            } else {
                TabView(selection: $currentPage) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { idx, url in
                        ReaderPage(url: url)
                            .tag(idx)
                            .onTapGesture { withAnimation { showUI.toggle() } }
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            VStack {
                if showUI {
                ReaderTopBar(manga: manga, chapter: chapter, page: currentPage, total: pages.count, offline: DownloadManager.shared.isDownloaded(mangaID: manga.id, chapterID: chapter.id)) { dismiss() }
                        .transition(.move(edge: .top))
                }
                Spacer()
                if showUI {
                    HStack {
                        Button { go(-1) } label: { Image(systemName: "chevron.left") }
                        Slider(value: Binding(get: { Double(currentPage) }, set: { currentPage = Int($0) }), in: 0...max(Double(pages.count - 1), 0))
                        Button { go(1) } label: { Image(systemName: "chevron.right") }
                    }
                    .padding().background(.ultraThinMaterial, in: .rect(cornerRadius: 16))
                    .padding()
                    .transition(.move(edge: .bottom))
                }
            }
        }
        .statusBarHidden(!showUI)
        .task { await load() }
        .onDisappear {
            // Save reading progress to history.
            if !pages.isEmpty {
                history.record(manga: manga, chapter: chapter, page: currentPage, totalPages: pages.count)
            }
        }
        .navigationBarHidden(true)
    }

    private func go(_ d: Int) {
        currentPage = min(max(currentPage + d, 0), max(pages.count - 1, 0))
    }

    private func load() async {
        // Offline-first: use downloaded pages if available.
        if let local = DownloadManager.shared.localPages(mangaID: manga.id, chapterID: chapter.id) {
            pages = local
            return
        }
        guard let source = repos.sources.first(where: { $0.id == manga.sourceID }) else { return }
        pages = (try? await APIClient.shared.pages(source, id: manga.id, chapter: chapter.id)) ?? []
    }
}

struct ReaderPage: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        GeometryReader { geo in
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: geo.size.width, height: geo.size.height)
            } else {
                ProgressView().tint(.white).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task { image = await ImageCache.shared.image(for: url) }
    }
}

struct ReaderTopBar: View {
    let manga: Manga
    let chapter: Chapter
    let page: Int
    let total: Int
    var offline = false
    let close: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: close) { Image(systemName: "xmark") }
            VStack(alignment: .leading) {
                Text(manga.title).font(.subheadline.bold()).lineLimit(1)
                Text(chapter.title.isEmpty ? "Chapter \(chapter.number)" : chapter.title)
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if offline {
                Image(systemName: "wifi.slash").font(.caption).foregroundStyle(.green)
            }
            Text("\(page + 1)/\(total)").font(.caption.monospacedDigit())
        }
        .padding().background(.ultraThinMaterial, in: .rect(cornerRadius: 16))
        .padding(.horizontal).padding(.top, 4)
    }
}
