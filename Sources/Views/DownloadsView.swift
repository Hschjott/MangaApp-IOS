import SwiftUI

struct DownloadsView: View {
    @StateObject private var dm = DownloadManager.shared

    var body: some View {
        NavigationStack {
            Group {
                if dm.downloads.isEmpty {
                    ContentUnavailableView("No downloads",
                        systemImage: "arrow.down.circle",
                        description: Text("Download chapters from a manga's chapter list for offline reading."))
                } else {
                    List {
                        Section {
                            HStack {
                                Label("Offline storage", systemImage: "internaldrive")
                                Spacer()
                                Text(dm.storageText).foregroundStyle(.secondary)
                            }
                        }

                        Section("Queue") {
                            ForEach(dm.downloads) { d in
                                DownloadRow(download: d)
                            }
                            .onDelete { idx in
                                idx.map { dm.downloads[$0] }.forEach { dm.cancel($0) }
                            }
                        }

                        if dm.downloads.contains(where: { $0.state == .done }) {
                            Section {
                                Button("Clear finished downloads", role: .destructive) {
                                    dm.clearFinished()
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Downloads")
            .toolbar { EditButton().disabled(dm.downloads.isEmpty) }
        }
    }
}

struct DownloadRow: View {
    @StateObject private var dm = DownloadManager.shared
    let download: DownloadManager.Download

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(download.mangaTitle).font(.headline).lineLimit(1)
                    Text(download.chapterTitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                stateButton
            }
            if download.state == .downloading || download.state == .queued {
                ProgressView(value: download.progress)
                    .tint(download.state == .downloading ? .accentColor : .secondary)
            }
            statusText.font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder private var stateButton: some View {
        switch download.state {
        case .downloading:
            Button { dm.pause(download) } label: { Image(systemName: "pause.circle.fill").font(.title2) }
        case .paused, .failed:
            Button { dm.resume(download) } label: { Image(systemName: "arrow.clockwise.circle.fill").font(.title2) }
        case .queued:
            Image(systemName: "clock").foregroundStyle(.secondary)
        case .done:
            Button { dm.deleteDownload(mangaID: download.mangaID, chapterID: download.chapterID) } label: {
                Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.green)
            }
        }
    }

    private var statusText: some View {
        let s: String
        switch download.state {
        case .queued: s = "Queued"
        case .downloading: s = "\(download.downloadedPages)/\(download.totalPages) pages"
        case .paused: s = "Paused at \(download.downloadedPages)/\(download.totalPages)"
        case .failed: s = "Failed — tap to retry"
        case .done: s = "Downloaded"
        }
        return Text(s)
    }
}

/// Compact per-chapter download control used in the chapter list.
struct DownloadButton: View {
    @StateObject private var dm = DownloadManager.shared
    let manga: Manga
    let chapter: Chapter

    private var existing: DownloadManager.Download? {
        dm.downloads.first { $0.mangaID == manga.id && $0.chapterID == chapter.id }
    }

    var body: some View {
        switch existing?.state {
        case .downloading:
            Button { dm.pause(existing!) } label: {
                ZStack {
                    Circle().stroke(.secondary.opacity(0.3), lineWidth: 2)
                    Circle().trim(from: 0, to: existing!.progress).stroke(.accentColor, lineWidth: 2)
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "pause.fill").font(.caption2)
                }
                .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
        case .queued:
            Button { dm.cancel(existing!) } label: {
                Image(systemName: "clock").foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        case .paused, .failed:
            Button { dm.resume(existing!) } label: {
                Image(systemName: "arrow.clockwise").foregroundStyle(.orange)
            }
            .buttonStyle(.plain)
        case .done:
            Button { dm.deleteDownload(mangaID: manga.id, chapterID: chapter.id) } label: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
            .buttonStyle(.plain)
        default:
            Button { dm.enqueue(manga: manga, chapter: chapter) } label: {
                Image(systemName: "arrow.down.circle").foregroundStyle(.accentColor)
            }
            .buttonStyle(.plain)
        }
    }
}
