import SwiftUI

struct RepositoriesView: View {
    @EnvironmentObject var repos: RepoStore
    @State private var showAdd = false
    @State private var newURL = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(repos.repositories) { repo in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(repo.name).font(.headline)
                                Spacer()
                                if repo.enabled {
                                    Text("Active").font(.caption).foregroundStyle(.green)
                                }
                            }
                            Text(repo.url.absoluteString).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            if let d = repo.lastSynced {
                                Text("Last synced \(d.formatted(.relative(presentation: .named)))").font(.caption2).foregroundStyle(.tertiary)
                            }
                        }
                        .swipeActions {
                            Button(role: .destructive) { repos.removeRepository(repo) } label: {
                                Label("Remove", systemImage: "trash")
                            }
                            Button {
                                if let i = repos.repositories.firstIndex(where: { $0.id == repo.id }) {
                                    repos.repositories[i].enabled.toggle(); repos.save()
                                }
                            } label: { Label(repo.enabled ? "Disable" : "Enable", systemImage: repo.enabled ? "pause" : "play") }
                            .tint(.orange)
                        }
                    }
                } header: {
                    Text("Repositories")
                } footer: {
                    Text("Sources are pulled from each repository manifest and refreshed automatically.")
                }

                Section("Available sources (\(repos.sources.count))") {
                    ForEach(repos.sources) { s in
                        Label {
                            VStack(alignment: .leading) {
                                Text(s.name)
                                Text("\(s.language.uppercased()) · \(s.baseURL)").font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Text(s.language.prefix(2).uppercased()).font(.caption2.bold())
                                .frame(width: 26, height: 26).background(.tint.opacity(0.15), in: .circle)
                        }
                    }
                }
            }
            .navigationTitle("Sources")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add Repo", systemImage: "plus") { showAdd = true }
                }
                ToolbarItem(placement: .topBarLeading) {
                    if repos.isSyncing { ProgressView() }
                }
            }
            .refreshable { await repos.syncAll() }
            .alert("Add Repository", isPresented: $showAdd) {
                TextField("https://…/manifest.json", text: $newURL)
                    .keyboardType(.URL).autocapitalization(.none).disableAutocorrection(true)
                Button("Cancel", role: .cancel) {}
                Button("Add") {
                    if let url = URL(string: newURL), url.scheme != nil {
                        Task { await repos.addRepository(url: url) }
                    }
                    newURL = ""
                }
            } message: {
                Text("Paste a repository manifest URL. The app will pull its source list and keep it updated automatically.")
            }
        }
    }
}
