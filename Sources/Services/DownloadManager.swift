import Foundation
import Combine
import UIKit

/// Downloads chapter pages to disk for offline reading.
@MainActor
final class DownloadManager: ObservableObject {
    static let shared = DownloadManager()

    enum State: String, Codable {
        case queued, downloading, paused, done, failed
    }

    struct Download: Identifiable, Codable {
        var id: String { mangaID + "/" + chapterID }
        var mangaID: String
        var mangaTitle: String
        var coverURL: URL?
        var chapterID: String
        var chapterTitle: String
        var totalPages: Int = 0
        var downloadedPages: Int = 0
        var state: State = .queued
        var progress: Double { totalPages == 0 ? 0 : Double(downloadedPages) / Double(totalPages) }
    }

    @Published var downloads: [Download] = []
    /// Currently active jobs keyed by download id.
    private var jobs: [String: Task<Void, Never>] = [:]
    private let maxConcurrent = 2
    private let defaults = UserDefaults.standard
    private let fileManager = FileManager.default
    private let manifestKey = "downloads"

    var dir: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Downloads")
    }

    init() { load() }

    // MARK: Persistence
    func load() {
        if let data = defaults.data(forKey: manifestKey),
           let d = try? JSONDecoder().decode([Download].self, from: data) {
            downloads = d.map { var x = $0; if x.state == .downloading || x.state == .queued { x.state = .paused }; return x }
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(downloads) { defaults.set(data, forKey: manifestKey) }
    }

    // MARK: Paths
    private func chapterDir(mangaID: String, chapterID: String) -> URL {
        dir.appendingPathComponent(mangaID, isDirectory: true)
           .appendingPathComponent(chapterID, isDirectory: true)
    }

    private func pageURL(_ dir: URL, _ i: Int) -> URL {
        dir.appendingPathComponent("page-\(String(format: "%04d", i + 1)).jpg")
    }

    /// Local file URLs if this chapter is fully downloaded.
    func localPages(mangaID: String, chapterID: String) -> [URL]? {
        guard let d = downloads.first(where: { $0.mangaID == mangaID && $0.chapterID == chapterID }),
              d.state == .done else { return nil }
        let cdir = chapterDir(mangaID: mangaID, chapterID: chapterID)
        let urls = (0..<d.totalPages).map { pageURL(cdir, $0) }
        return urls.allSatisfy { fileManager.fileExists(atPath: $0.path) } ? urls : nil
    }

    func isDownloaded(mangaID: String, chapterID: String) -> Bool {
        localPages(mangaID: mangaID, chapterID: chapterID) != nil
    }

    // MARK: Queue control
    func enqueue(manga: Manga, chapter: Chapter) {
        let id = manga.id + "/" + chapter.id
        guard downloads.first(where: { $0.id == id }) == nil else { return }
        downloads.insert(Download(mangaID: manga.id,
                                  mangaTitle: manga.title,
                                  coverURL: manga.coverURL,
                                  chapterID: chapter.id,
                                  chapterTitle: chapter.title.isEmpty ? "Chapter \(chapter.number)" : chapter.title),
                         at: 0)
        save()
        pump()
    }

    func enqueueAll(manga: Manga, chapters: [Chapter]) {
        for ch in chapters { enqueue(manga: manga, chapter: ch) }
    }

    func pause(_ d: Download) {
        jobs[d.id]?.cancel()
        jobs[d.id] = nil
        update(id: d.id) { $0.state = .paused }
        pump()
    }

    func resume(_ d: Download) {
        update(id: d.id) { $0.state = .queued }
        pump()
    }

    func cancel(_ d: Download) {
        jobs[d.id]?.cancel()
        jobs[d.id] = nil
        try? fileManager.removeItem(at: chapterDir(mangaID: d.mangaID, chapterID: d.chapterID))
        downloads.removeAll { $0.id == d.id }
        save()
        pump()
    }

    func deleteDownload(mangaID: String, chapterID: String) {
        try? fileManager.removeItem(at: chapterDir(mangaID: mangaID, chapterID: chapterID))
        downloads.removeAll { $0.mangaID == mangaID && $0.chapterID == chapterID }
        save()
    }

    func clearFinished() {
        downloads.filter { $0.state == .done }.forEach { cancel($0) }
    }

    // MARK: Engine
    /// Fill free slots from the queue.
    private func pump() {
        let active = downloads.filter { $0.state == .downloading }.count
        let slots = max(0, maxConcurrent - active)
        guard slots > 0 else { return }
        let candidates = downloads.filter { $0.state == .queued }.prefix(slots)
        for d in candidates { start(d) }
    }

    private func start(_ d: Download) {
        update(id: d.id) { $0.state = .downloading }
        jobs[d.id] = Task {
            do {
                // 1. resolve page list
                let pages: [URL]
                if let source = RepoStore.shared.sources.first(where: { $0.id == repoSourceID(for: d) }) {
                    pages = try await APIClient.shared.pages(source, id: d.mangaID, chapter: d.chapterID)
                } else {
                    throw URLError(.cannotFindHost)
                }
                guard !Task.isCancelled else { return }
                update(id: d.id) { $0.totalPages = pages.count; $0.downloadedPages = 0 }

                // 2. download pages
                let cdir = chapterDir(mangaID: d.mangaID, chapterID: d.chapterID)
                try? fileManager.createDirectory(at: cdir, withIntermediateDirectories: true)
                let session = URLSession.shared
                for (i, url) in pages.enumerated() {
                    if Task.isCancelled { return }
                    let (data, resp) = try await session.data(from: url)
                    guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else { throw URLError(.badServerResponse) }
                    try data.write(to: pageURL(cdir, i))
                    update(id: d.id) { $0.downloadedPages = i + 1 }
                }
                update(id: d.id) { $0.state = .done }
            } catch {
                if !Task.isCancelled { update(id: d.id) { $0.state = .failed } }
            }
            jobs[d.id] = nil
            pump()
        }
    }

    /// Recover the source id for a download by matching the manga in the library.
    private func repoSourceID(for d: Download) -> String? {
        LibraryStore.shared.entries.first { $0.manga.id == d.mangaID }?.manga.sourceID
    }

    private func update(id: String, _ block: (inout Download) -> Void) {
        guard let i = downloads.firstIndex(where: { $0.id == id }) else { return }
        block(&downloads[i])
        save()
    }

    // MARK: Storage
    var storageBytes: Int {
        ((try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []).isEmpty ? 0 : dirSize(dir)
    }

    private func dirSize(_ url: URL) -> Int {
        guard let items = try? fileManager.contentsOfDirectory(at: url, includingPropertiesForKeys: [.fileSizeKeyKey, .isDirectoryKey]) else { return 0 }
        return items.reduce(0) { total, item in
            let v = try? item.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
            if v?.isDirectory == true { return total + dirSize(item) }
            return total + (v?.fileSize ?? 0)
        }
    }

    var storageText: String { String(format: "%.1f MB", Double(storageBytes) / 1e6) }

    var activeCount: Int {
        downloads.filter { $0.state == .downloading || $0.state == .queued }.count
    }
}
