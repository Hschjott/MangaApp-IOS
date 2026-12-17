import SwiftUI

struct HistoryView: View {
    @StateObject private var history = HistoryStore.shared
    @State private var selection: HistoryStore.Record?

    var body: some View {
        NavigationStack {
            Group {
                if history.records.isEmpty {
                    ContentUnavailableView("No history yet",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("Manga you read will appear here."))
                } else {
                    List {
                        ForEach(grouped, id: \.key) { section in
                            Section(section.key) {
                                ForEach(section.value) { rec in
                                    Button {
                                        Task { await continueReading(rec) }
                                    } label: {
                                        HistoryRow(record: rec)
                                    }
                                }
                                .onDelete { idx in
                                    section.value.enumerated().forEach { i, r in
                                        if idx.contains(i) { history.remove(r) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("History")
            .toolbar {
                EditButton()
                    .disabled(history.records.isEmpty)
            }
            .navigationDestination(item: $selection) { rec in
                if let manga = findManga(rec) {
                    ReaderView(manga: manga, chapter: Chapter(id: rec.chapterID, number: 0, title: rec.chapterTitle, url: ""))
                } else {
                    ContentUnavailableView("Source unavailable",
                        systemImage: "exclamationmark.triangle",
                        description: Text("This manga's source is not currently installed."))
                }
            }
        }
    }

    private var grouped: [(key: String, value: [HistoryStore.Record])] {
        let cal = Calendar.current
        var buckets: [String: [HistoryStore.Record]] = [:]
        for rec in history.records {
            let label = cal.isDateInToday(rec.readAt) ? "Today"
                : cal.isDateInYesterday(rec.readAt) ? "Yesterday"
                : rec.readAt.formatted(date: .abbreviated, time: .omitted)
            buckets[label, default: []].append(rec)
        }
        let order = ["Today", "Yesterday"]
        return buckets.sorted {
            let ai = order.firstIndex(of: $0.key) ?? Int.max
            let bi = order.firstIndex(of: $1.key) ?? Int.max
            return ai != bi ? ai < bi : $0.key > $1.key
        }.map { ($0.key, $0.value) }
    }

    private func findManga(_ rec: HistoryStore.Record) -> Manga? {
        // Reconstruct a minimal manga handle; the reader only needs id + sourceID.
        LibraryStore.shared.entries.first { $0.manga.id == rec.mangaID }?.manga
    }

    private func continueReading(_ rec: HistoryStore.Record) async {
        selection = rec
    }
}

struct HistoryRow: View {
    let record: HistoryStore.Record
    @State private var cover: UIImage?

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 8)
                .fill(.secondary.opacity(0.15))
                .frame(width: 44, height: 60)
                .overlay {
                    if let cover {
                        Image(uiImage: cover).resizable().scaledToFill().clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(record.mangaTitle).font(.headline).lineLimit(1).foregroundStyle(.primary)
                Text(record.chapterTitle).font(.subheadline).foregroundStyle(.secondary)
                ProgressView(value: Double(record.page + 1), total: Double(record.totalPages))
                    .tint(.accentColor)
                Text("\(record.page + 1) of \(record.totalPages) pages · \(record.readAt.formatted(.relative(presentation: .named)))")
                    .font(.caption2).foregroundStyle(.tertiary)
            }
        }
        .task { if let url = record.coverURL { cover = await ImageCache.shared.image(for: url) } }
    }
}
