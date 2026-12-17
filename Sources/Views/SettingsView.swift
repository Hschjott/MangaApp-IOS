import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var updater: AutoUpdater
    @EnvironmentObject var repos: RepoStore
    @State private var cacheSize = "0 MB"

    let intervals = [15, 30, 60, 180, 360, 720]

    var body: some View {
        NavigationStack {
            Form {
                Section("Auto Update") {
                    Picker("Sync interval", selection: $updater.intervalMinutes) {
                        ForEach(intervals, id: \.self) { m in
                            Text(m < 60 ? "\(m) minutes" : "\(m/60) hours").tag(m)
                        }
                    }
                    HStack {
                        Text("Last sync")
                        Spacer()
                        Text(repos.lastSync?.formatted(.relative(presentation: .named)) ?? "Never")
                            .foregroundStyle(.secondary)
                    }
                    Button("Sync now") { Task { await repos.syncAll() } }
                        .disabled(repos.isSyncing)
                }

                Section("Reading") {
                    Toggle("Show page numbers", isOn: .constant(true))
                    Picker("Default reader direction", selection: .constant(0)) {
                        Text("Left to right").tag(0)
                        Text("Right to left").tag(1)
                        Text("Vertical").tag(2)
                    }
                }

                Section("Storage") {
                    HStack { Text("Image cache"); Spacer(); Text(cacheSize).foregroundStyle(.secondary) }
                    Button("Clear cache", role: .destructive) { clearCache() }
                }

                Section("About") {
                    LabeledContent("Version", value: "1.0")
                    Text("Optimized for iPhone 16/17 series and iPhone Duo. Background updates require Background Fetch enabled.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .onAppear { cacheSize = computeCacheSize() }
        }
    }

    private func cacheDir() -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("covers")
    }

    private func computeCacheSize() -> String {
        let files = (try? FileManager.default.contentsOfDirectory(at: cacheDir(), includingPropertiesForKeys: [.fileSizeKeyKey])) ?? []
        let bytes = files.reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
        return String(format: "%.1f MB", Double(bytes) / 1e6)
    }

    private func clearCache() {
        try? FileManager.default.removeItem(at: cacheDir())
        cacheSize = "0 MB"
    }
}
