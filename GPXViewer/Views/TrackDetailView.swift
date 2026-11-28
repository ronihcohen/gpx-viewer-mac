import SwiftUI
import MapKit

struct TrackDetailView: View {
    let summary: TrackSummary

    @AppStorage("unitSystem") private var units: UnitSystem = .localeDefault
    @AppStorage("mapStyle") private var mapStyle: MapStyleOption = .standard
    @AppStorage("showInspector") private var showInspector = true

    @State private var state: LoadState = .loading
    @State private var selectedPoint: ProfilePoint?
    @State private var position: MapCameraPosition = .automatic

    private enum LoadState {
        case loading
        case loaded(LoadedTrack)
        case failed(String)
    }

    private var track: LoadedTrack? {
        if case .loaded(let t) = state { return t }
        return nil
    }

    var body: some View {
        content
            .navigationTitle(summary.title)
            .navigationSubtitle(subtitle)
            .inspector(isPresented: $showInspector) {
                Group {
                    if let track {
                        TrackInspector(summary: summary, track: track, units: units) { wp in
                            withAnimation {
                                position = .camera(MapCamera(centerCoordinate: wp.coordinate, distance: 1500))
                            }
                        }
                    } else {
                        Color.clear
                    }
                }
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
                        if let track { withAnimation { position = .rect(track.fitRect) } }
                    } label: {
                        Label("Fit Track", systemImage: "scope")
                    }
                    .help("Zoom to fit the whole track")
                    .disabled(track == nil)

                    ShareLink(item: summary.url)
                        .help("Share the GPX file")

                    Button { showInspector.toggle() } label: {
                        Label("Inspector", systemImage: "sidebar.trailing")
                    }
                    .help("Show or hide track details (⌥⌘I)")
                }
            }
            .task(id: summary.url) {
                do {
                    let loaded = try await LoadedTrack.load(url: summary.url)
                    position = .rect(loaded.fitRect)
                    state = .loaded(loaded)
                } catch {
                    state = .failed(error.localizedDescription)
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch state {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ContentUnavailableView("Can't Open Track",
                                   systemImage: "exclamationmark.triangle",
                                   description: Text(message))
        case .loaded(let track):
            VStack(spacing: 0) {
                TrackMapView(items: [MapTrackItem(id: summary.url, track: track, color: .accentColor)],
                             selectedPoint: selectedPoint, style: mapStyle, position: $position)

                if track.stats.profile.count > 1 {
                    Divider()
                    ElevationChartView(profile: track.stats.profile, units: units,
                                       selection: $selectedPoint)
                        .frame(height: 150)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 14)
                        .background(.background)
                }
            }
        }
    }

    private var subtitle: String {
        var parts: [String] = []
        if let d = summary.distance { parts.append(units.distance(d)) }
        if let date = summary.date { parts.append(date.formatted(date: .abbreviated, time: .shortened)) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Inspector

private struct TrackInspector: View {
    let summary: TrackSummary
    let track: LoadedTrack
    let units: UnitSystem
    let onSelectWaypoint: (GPXWaypoint) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if track.stats.pointCount > 0 {
                    InspectorSection("Statistics") {
                        StatsGridView(stats: track.stats, units: units)
                    }
                }
                if !track.file.waypoints.isEmpty {
                    InspectorSection("Waypoints") {
                        WaypointList(waypoints: track.file.waypoints, units: units,
                                     onSelect: onSelectWaypoint)
                    }
                }
                InspectorSection("File") {
                    FileInfoView(summary: summary, track: track)
                }
            }
            .padding(16)
        }
    }
}

struct InspectorSection<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
            content
        }
    }
}

private struct WaypointList: View {
    let waypoints: [GPXWaypoint]
    let units: UnitSystem
    let onSelect: (GPXWaypoint) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(waypoints) { wp in
                Button { onSelect(wp) } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundStyle(.orange)
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(wp.name ?? "Waypoint").font(.callout.weight(.semibold))
                            if let desc = wp.description {
                                Text(desc).font(.caption).foregroundStyle(.secondary)
                            }
                            Text(coordinateText(wp))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Show on map")
            }
        }
    }

    private func coordinateText(_ wp: GPXWaypoint) -> String {
        var s = String(format: "%.5f, %.5f", wp.latitude, wp.longitude)
        if let e = wp.elevation { s += " · " + units.elevation(e) }
        return s
    }
}

private struct FileInfoView: View {
    let summary: TrackSummary
    let track: LoadedTrack

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
            row("Name", summary.url.lastPathComponent)
            if let creator = track.file.creator { row("Created by", creator) }
            row("Tracks", "\(track.file.tracks.filter { $0.kind == .track }.count)")
            let routes = track.file.tracks.filter { $0.kind == .route }.count
            if routes > 0 { row("Routes", "\(routes)") }
            row("Segments", "\(track.stats.segmentCount)")
            row("Points", track.stats.pointCount.formatted())
        }
        .font(.callout)

        if let desc = track.file.description {
            Text(desc)
                .font(.caption)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }

        Button("Show in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([summary.url])
        }
        .controlSize(.small)
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value).textSelection(.enabled).lineLimit(2)
        }
    }
}
