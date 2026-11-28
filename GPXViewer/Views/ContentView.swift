import SwiftUI
import AppKit

struct ContentView: View {
    @Environment(TrackLibrary.self) private var library
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("unitSystem") private var units: UnitSystem = .localeDefault

    @State private var selection: URL?
    @State private var searchText = ""
    @State private var isDropTargeted = false

    private var filteredItems: [TrackSummary] {
        guard !searchText.isEmpty else { return library.items }
        return library.items.filter { $0.title.localizedCaseInsensitiveContains(searchText) }
    }

    private var selectedItem: TrackSummary? {
        selection.flatMap { url in library.items.first { $0.url == url } }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 220, ideal: 270, max: 380)
        } detail: {
            if let item = selectedItem {
                TrackDetailView(summary: item)
                    .id(item.url)
            } else {
                ContentUnavailableView {
                    Label("No Track Selected", systemImage: "map")
                } description: {
                    Text("Choose a track in the sidebar, or drag GPX files into this window.")
                } actions: {
                    Button("Open GPX…") { library.presentOpenPanel() }
                }
            }
        }
        .searchable(text: $searchText, placement: .sidebar, prompt: "Search")
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter { ["gpx", "xml"].contains($0.pathExtension.lowercased()) }
            guard !files.isEmpty else { return false }
            library.open(files)
            return true
        } isTargeted: { isDropTargeted = $0 }
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.accentColor, lineWidth: 3)
                    .padding(3)
                    .allowsHitTesting(false)
            }
        }
        .task {
            await library.reload()
            selection = library.requestedSelection ?? selection ?? library.items.first?.url
            library.requestedSelection = nil
        }
        .onChange(of: library.requestedSelection) { _, url in
            guard let url else { return }
            searchText = ""
            selection = url
            library.requestedSelection = nil
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await library.reload() } }
        }
        .alert("Couldn't Open File",
               isPresented: Binding(get: { library.importError != nil },
                                    set: { if !$0 { library.importError = nil } }),
               presenting: library.importError) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
    }

    private var sidebar: some View {
        List(selection: $selection) {
            ForEach(filteredItems) { item in
                TrackRow(item: item, units: units)
                    .tag(item.url)
                    .contextMenu {
                        Button("Show in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([item.url])
                        }
                        Divider()
                        Button("Move to Trash", role: .destructive) { delete(item) }
                    }
            }
        }
        .onDeleteCommand {
            if let item = selectedItem { delete(item) }
        }
        .overlay {
            if library.items.isEmpty && !library.isLoading {
                ContentUnavailableView {
                    Label("No Tracks", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                } description: {
                    Text("Open a GPX file to get started.")
                } actions: {
                    Button("Open GPX…") { library.presentOpenPanel() }
                }
            } else if !searchText.isEmpty && filteredItems.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .toolbar {
            ToolbarItem {
                Button { library.presentOpenPanel() } label: {
                    Label("Open GPX", systemImage: "plus")
                }
                .help("Open GPX files (⌘O)")
            }
        }
    }

    private func delete(_ item: TrackSummary) {
        if selection == item.url {
            let items = filteredItems
            if let index = items.firstIndex(of: item) {
                let next = items.indices.contains(index + 1) ? items[index + 1]
                         : (index > 0 ? items[index - 1] : nil)
                selection = next?.url
            }
        }
        library.delete(item)
    }
}

private struct TrackRow: View {
    let item: TrackSummary
    let units: UnitSystem

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: item.isReadable ? "point.topleft.down.to.point.bottomright.curvepath"
                                              : "exclamationmark.triangle")
                .font(.title3)
                .foregroundStyle(item.isReadable ? Color.accentColor : .orange)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 3)
    }

    private var subtitle: String {
        guard item.isReadable else { return "Couldn't read this file" }
        var parts: [String] = []
        if let d = item.distance { parts.append(units.distance(d)) }
        else if item.waypointCount > 0 { parts.append("\(item.waypointCount) waypoints") }
        if let date = item.date { parts.append(date.formatted(date: .abbreviated, time: .omitted)) }
        return parts.joined(separator: " · ")
    }
}

struct SettingsView: View {
    @AppStorage("unitSystem") private var units: UnitSystem = .localeDefault
    @AppStorage("mapStyle") private var mapStyle: MapStyleOption = .standard

    var body: some View {
        Form {
            Picker("Units:", selection: $units) {
                ForEach(UnitSystem.allCases) { Text($0.title).tag($0) }
            }
            Picker("Map style:", selection: $mapStyle) {
                ForEach(MapStyleOption.allCases) { Text($0.title).tag($0) }
            }
        }
        .padding(20)
        .frame(width: 380)
    }
}
