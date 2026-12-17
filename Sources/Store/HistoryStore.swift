import Foundation
import Combine

@MainActor
final class HistoryStore: ObservableObject {
    static let shared = HistoryStore()

    struct Record: Identifiable, Codable {
        var id: String { mangaID + chapterID }
        var mangaID: String
        var mangaTitle: String
        var coverURL: URL?
        var chapterID: String
        var chapterTitle: String
        var page: Int
        var totalPages: Int
        var readAt: Date
    }

    @Published var records: [Record] = []
    private let defaults = UserDefaults.standard
    private let key = "history"
    private let maxRecords = 500

    init() { load() }

    func load() {
        guard let data = defaults.data(forKey: key),
              let r = try? JSONDecoder().decode([Record].self, from: data) else { return }
        records = r
    }

    func save() {
        if let data = try? JSONEncoder().encode(records) { defaults.set(data, forKey: key) }
    }

    /// Record (or update) progress on a chapter.
    func record(manga: Manga, chapter: Chapter, page: Int, totalPages: Int) {
        let rec = Record(mangaID: manga.id,
                         mangaTitle: manga.title,
                         coverURL: manga.coverURL,
                         chapterID: chapter.id,
                         chapterTitle: chapter.title.isEmpty ? "Chapter \(chapter.number)" : chapter.title,
                         page: page, totalPages: max(totalPages, 1),
                         readAt: Date())
        records.removeAll { $0.mangaID == manga.id && $0.chapterID == chapter.id }
        records.insert(rec, at: 0)
        if records.count > maxRecords { records = Array(records.prefix(maxRecords)) }
        save()
    }

    func remove(_ rec: Record) {
        records.removeAll { $0.id == rec.id }
        save()
    }

    func removeAll() { records = []; save() }

    /// Most recent record per manga, for Continue Reading.
    var continueReading: [Record] {
        var seen = Set<String>()
        return records.filter { seen.insert($0.mangaID).inserted }
    }

    func progress(for manga: Manga) -> Record? {
        records.first { $0.mangaID == manga.id }
    }
}
