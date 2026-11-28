import SwiftUI
import MapKit

/// Several tracks on one map, each in its own color, with a legend and totals.
struct MultiTrackView: View {
    /// Selected tracks, in sidebar order (which also decides their colors).
    let summaries: [TrackSummary]
    /// Shows a single track on its own.
    let onOpen: (URL) -> Void

    @AppStorage("unitSystem") private var units: UnitSystem = .localeDefault
    @AppStorage("mapStyle") private var mapStyle: MapStyleOption = .standard
    @AppStorage("showInspector") private var showInspector = true

    /// Parsed tracks, kept while the selection changes so they load only once.
    @State private var cache: [URL: LoadedTrack] = [:]
    @State private var failures: [URL: String] = [:]
    @State private var position: MapCameraPosition = .automatic
    @State private var highlighted: URL?

    struct Entry: Identifiable {
        let summary: TrackSummary
        let track: LoadedTrack
        let color: Color
        var id: URL { summary.url }
    }

    private var entries: [Entry] {
        summaries.enumerated().compactMap { index, summary in
            cache[summary.url].map { Entry(summary: summary, track: $0, color: TrackPalette.color(at: index)) }
        }
    }

    private var isLoading: Bool {
        summaries.contains { cache[$0.url] == nil && failures[$0.url] == nil }
    }

    private var fitRect: MKMapRect? { entries.map(\.track).combinedFitRect }

    var body: some View {
        content
            .navigationTitle("\(summaries.count) Tracks")
            .navigationSubtitle("\(units.distance(entries.reduce(0) { $0 + $1.track.stats.distance })) in total")
            .inspector(isPresented: $showInspector) {
                MultiTrackInspector(entries: entries,
                                    failed: summaries.filter { failures[$0.url] != nil },
                                    units: units,
                                    highlighted: $highlighted,
                                    onZoom: zoom(to:),
                                    onOpen: onOpen)
                    .inspectorColumnWidth(min: 260, ideal: 300, max: 440)
            }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Picker("Map Style", selection: $mapStyle) {
                        ForEach(MapStyleOption.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .help("Map style")

                    Button {
                        if let fitRect { withAnimation { position = .rect(fitRect) } }
                    } label: {
                        Label("Fit All", systemImage: "scope")
                    }
                    .help("Zoom to fit all selected tracks")
                    .disabled(entries.isEmpty)

                    ShareLink(items: summaries.map(\.url))
                        .help("Share the GPX files")

                    Button { showInspector.toggle() } label: {
                        Label("Inspector", systemImage: "sidebar.trailing")
                    }
                    .help("Show or hide the track list (⌥⌘I)")
                }
            }
            .task(id: summaries.map(\.url)) {
                await loadMissing()
                if let fitRect { withAnimation { position = .rect(fitRect) } }
            }
    }

    @ViewBuilder
    private var content: some View {
        if entries.isEmpty && isLoading {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if entries.isEmpty {
            ContentUnavailableView("Can't Open These Tracks", systemImage: "exclamationmark.triangle")
        } else {
            TrackMapView(items: entries.map { entry in
                             MapTrackItem(id: entry.id, track: entry.track, color: entry.color,
                                          emphasis: emphasis(for: entry.id))
                         },
                         style: mapStyle, position: $position)
        }
    }

    private func emphasis(for id: URL) -> MapTrackItem.Emphasis {
        guard let highlighted else { return .normal }
        return highlighted == id ? .highlighted : .dimmed
    }

    private func zoom(to entry: Entry) {
        withAnimation { position = .rect(entry.track.fitRect) }
    }

    /// Parses the selected tracks that aren't loaded yet, in parallel.
    private func loadMissing() async {
        let missing = summaries.map(\.url).filter { cache[$0] == nil && failures[$0] == nil }
        guard !missing.isEmpty else { return }
        await withTaskGroup(of: (URL, Result<LoadedTrack, Error>).self) { group in
            for url in missing {
                group.addTask {
                    do { return (url, .success(try await LoadedTrack.load(url: url))) }
                    catch { return (url, .failure(error)) }
                }
            }
            for await (url, result) in group {
                switch result {
                case .success(let track): cache[url] = track
                case .failure(let error): failures[url] = error.localizedDescription
                }
            }
        }
    }
}

// MARK: - Inspector

private struct MultiTrackInspector: View {
    let entries: [MultiTrackView.Entry]
    let failed: [TrackSummary]
    let units: UnitSystem
    @Binding var highlighted: URL?
    let onZoom: (MultiTrackView.Entry) -> Void
    let onOpen: (URL) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                InspectorSection("Tracks") {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(entries) { entry in row(entry) }
                        ForEach(failed) { summary in
                            Label("\(summary.title): couldn't be read", systemImage: "exclamationmark.triangle")
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .padding(6)
                        }
                    }
                    Text("Hover to highlight a track; click to zoom to it.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if !entries.isEmpty {
                    InspectorSection("Totals") { totals }
                }
            }
            .padding(16)
        }
    }

    private func row(_ entry: MultiTrackView.Entry) -> some View {
        HStack(spacing: 8) {
            Button { onZoom(entry) } label: {
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(entry.color)
                        .frame(width: 5, height: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.summary.title)
                            .font(.callout.weight(.semibold))
                            .lineLimit(1)
                        Text(detail(entry.track.stats))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Zoom to \(entry.summary.title)")

            Button { onOpen(entry.id) } label: {
                Image(systemName: "arrow.forward.circle")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Show this track on its own")
        }
        .padding(6)
        .background(highlighted == entry.id ? Color.primary.opacity(0.08) : .clear,
                    in: RoundedRectangle(cornerRadius: 6))
        .onHover { inside in
            if inside { highlighted = entry.id } else if highlighted == entry.id { highlighted = nil }
        }
    }

    private func detail(_ stats: TrackStats) -> String {
        var parts = [units.distance(stats.distance)]
        if stats.maxElevation != nil { parts.append("↗ " + units.elevation(stats.elevationGain)) }
        if let duration = stats.duration { parts.append(DurationFormat.string(duration)) }
        return parts.joined(separator: " · ")
    }

    private var totals: some View {
        let stats = entries.map(\.track.stats)
        let distance = stats.reduce(0) { $0 + $1.distance }
        let gain = stats.reduce(0) { $0 + $1.elevationGain }
        let moving = stats.reduce(0) { $0 + $1.movingTime }
        let points = stats.reduce(0) { $0 + $1.pointCount }
        return Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
            totalRow("Tracks", "\(entries.count)")
            totalRow("Distance", units.distance(distance))
            if stats.contains(where: { $0.maxElevation != nil }) {
                totalRow("Elevation gain", units.elevation(gain))
            }
            if moving > 0 { totalRow("Moving time", DurationFormat.string(moving)) }
            totalRow("Points", points.formatted())
        }
        .font(.callout)
    }

    private func totalRow(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value).monospacedDigit()
        }
    }
}
