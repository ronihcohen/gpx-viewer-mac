import SwiftUI
import MapKit

enum MapStyleOption: String, CaseIterable, Identifiable {
    case standard, hybrid, imagery

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "Standard"
        case .hybrid: return "Hybrid"
        case .imagery: return "Satellite"
        }
    }

    // `.automatic` keeps the map flat when viewed from above and switches to 3D
    // terrain when tilted. With `.realistic`, MapKit doesn't place SwiftUI
    // annotations (the start/finish badges) on satellite imagery until terrain
    // has loaded and the camera moves, so they were invisible on load.
    var mapStyle: MapStyle {
        switch self {
        case .standard: return .standard(elevation: .automatic, pointsOfInterest: .excludingAll)
        case .hybrid: return .hybrid(elevation: .automatic)
        case .imagery: return .imagery(elevation: .automatic)
        }
    }
}

/// Colors for tracks shown together on one map.
enum TrackPalette {
    static let colors: [Color] = [.blue, .orange, .green, .pink, .purple, .teal,
                                  .red, .yellow, .brown, .indigo, .mint, .cyan]

    static func color(at index: Int) -> Color { colors[index % colors.count] }
}

/// One track to draw on the map.
struct MapTrackItem: Identifiable {
    enum Emphasis { case normal, highlighted, dimmed }

    let id: URL
    let track: LoadedTrack
    let color: Color
    var emphasis: Emphasis = .normal
}

struct TrackMapView: View {
    let items: [MapTrackItem]
    var selectedPoint: ProfilePoint?
    var style: MapStyleOption
    @Binding var position: MapCameraPosition

    /// "Start"/"Finish" labels only when a single track is shown.
    private var showsEndpointTitles: Bool { items.count == 1 }

    /// Highlighted track drawn last, so it sits on top.
    private var orderedItems: [MapTrackItem] {
        items.filter { $0.emphasis != .highlighted } + items.filter { $0.emphasis == .highlighted }
    }

    var body: some View {
        Map(position: $position) {
            ForEach(orderedItems) { item in
                ForEach(Array(item.track.polylines.enumerated()), id: \.offset) { _, coordinates in
                    MapPolyline(coordinates: coordinates)
                        .stroke(.white.opacity(opacity(item)),
                                style: StrokeStyle(lineWidth: lineWidth(item) + 3, lineCap: .round, lineJoin: .round))
                    MapPolyline(coordinates: coordinates)
                        .stroke(item.color.opacity(opacity(item)),
                                style: StrokeStyle(lineWidth: lineWidth(item), lineCap: .round, lineJoin: .round))
                }
            }

            ForEach(orderedItems) { item in
                if let start = item.track.start {
                    Annotation("Start", coordinate: start, anchor: .center) {
                        EndpointBadge(systemImage: "play.fill", color: .green)
                            .opacity(opacity(item))
                    }
                    .annotationTitles(showsEndpointTitles ? .automatic : .hidden)
                }
                if let finish = item.track.finish, item.track.stats.pointCount > 1 {
                    Annotation("Finish", coordinate: finish, anchor: .center) {
                        EndpointBadge(systemImage: "flag.checkered", color: .red)
                            .opacity(opacity(item))
                    }
                    .annotationTitles(showsEndpointTitles ? .automatic : .hidden)
                }

                ForEach(item.track.file.waypoints) { wp in
                    Marker(wp.name ?? "Waypoint", systemImage: "mappin", coordinate: wp.coordinate)
                        .tint(.orange)
                }
            }

            if let selectedPoint {
                Annotation("", coordinate: selectedPoint.coordinate, anchor: .center) {
                    Circle()
                        .fill(.white)
                        .frame(width: 16, height: 16)
                        .overlay(Circle().stroke(Color.accentColor, lineWidth: 4))
                        .shadow(radius: 2)
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(style.mapStyle)
        .mapControls {
            MapCompass()
            MapScaleView()
            MapZoomStepper()
            MapPitchToggle()
        }
    }

    private func lineWidth(_ item: MapTrackItem) -> CGFloat {
        item.emphasis == .highlighted ? 6 : 4
    }

    private func opacity(_ item: MapTrackItem) -> Double {
        item.emphasis == .dimmed ? 0.35 : 1
    }
}

extension Array where Element == LoadedTrack {
    /// Map rect that fits all the tracks.
    var combinedFitRect: MKMapRect? {
        map(\.fitRect).reduce(nil) { partial, rect in partial.map { $0.union(rect) } ?? rect }
    }
}

private struct EndpointBadge: View {
    let systemImage: String
    let color: Color

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 24, height: 24)
            .background(color, in: Circle())
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .shadow(radius: 2)
    }
}
