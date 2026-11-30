import SwiftUI
import AppKit

struct ContentView: View {
    @Environment(TrackLibrary.self) private var library
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("unitSystem") private var units: UnitSystem = .localeDefault

    @State private var selection: Set<URL> = []
    @State private var searchText = ""
    @State private var isDropTargeted = false
    /// Bumped after the window enters or leaves full screen, to rebuild the detail view.
    @State private var fullScreenGeneration = 0

    private var filteredItems: [TrackSummary] {
        guard !searchText.isEmpty else { return library.items }
        return library.items.filter { $0.title.localizedCaseInsensitiveContains(searchText) }
    }

    /// Selected tracks, in sidebar order.
    private var selectedItems: [TrackSummary] {
        library.items.filter { selection.contains($0.url) }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 220, ideal: 270, max: 380)
        } detail: {
            detail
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
            if let requested = library.requestedSelection {
                selection = requested
            } else if selection.isEmpty, let first = library.items.first {
                selection = [first.url]
            }
            library.requestedSelection = nil
        }
        .onChange(of: library.requestedSelection) { _, urls in
            guard let urls else { return }
            searchText = ""
            selection = urls
            library.requestedSelection = nil
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await library.reload() } }
        }
        // After the full-screen transition, MapKit can be left covered by a
        // blurred copy of itself until the view is rebuilt (switching tracks
        // cleared it), so rebuild the detail view once the window settles.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didEnterFullScreenNotification)) { _ in
            rebuildDetailAfterFullScreenChange()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didExitFullScreenNotification)) { _ in
            rebuildDetailAfterFullScreenChange()
        }
        .alert("Couldn't Open File",
               isPresented: Binding(get: { library.importError != nil },
                                    set: { if !$0 { library.importError = nil } }),
               presenting: library.importError) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
    }

    @ViewBuilder
    private var detail: some View {
        let items = selectedItems
        if items.count == 1 {
            TrackDetailView(summary: items[0])
                .id(DetailIdentity(urls: [items[0].url], generation: fullScreenGeneration))
        } else if items.count > 1 {
            MultiTrackView(summaries: items) { url in selection = [url] }
                .id(fullScreenGeneration)
        } else {
            ContentUnavailableView {
                Label("No Track Selected", systemImage: "map")
            } description: {
                Text("Choose a track in the sidebar, or ⌘-click several to see them together. You can also drag GPX files into this window.")
            } actions: {
                Button("Open GPX…") { library.presentOpenPanel() }
            }
        }
    }

    private var sidebar: some View {
        List(selection: $selection) {
            ForEach(filteredItems) { item in
                TrackRow(item: item, units: units)
                    .tag(item.url)
            }
        }
        .contextMenu(forSelectionType: URL.self) { urls in
            if !urls.isEmpty {
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting(Array(urls))
                }
                Divider()
                Button(urls.count > 1 ? "Move \(urls.count) Tracks to Trash" : "Move to Trash",
                       role: .destructive) { delete(urls) }
            }
        }
        .onDeleteCommand { delete(selection) }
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

    private struct DetailIdentity: Hashable {
        let urls: [URL]
        let generation: Int
    }

    private func rebuildDetailAfterFullScreenChange() {
        Task { @MainActor in
            // Let the full-screen animation and layout finish first.
            try? await Task.sleep(for: .milliseconds(300))
            fullScreenGeneration += 1
        }
    }

    /// Moves the given tracks to the Trash and selects the next remaining one.
    private func delete(_ urls: Set<URL>) {
        let items = filteredItems
        let removing = items.filter { urls.contains($0.url) }
        guard let firstIndex = items.firstIndex(where: { urls.contains($0.url) }),
              let lastIndex = items.lastIndex(where: { urls.contains($0.url) }) else { return }
        if !selection.isDisjoint(with: urls) {
            let next = items[(lastIndex + 1)...].first { !urls.contains($0.url) }
                    ?? items[..<firstIndex].last
            selection = next.map { [$0.url] } ?? []
        }
        removing.forEach(library.delete)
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
