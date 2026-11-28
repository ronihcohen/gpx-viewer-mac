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

struct TrackMapView: View {
    let track: LoadedTrack
    var selectedPoint: ProfilePoint?
    var style: MapStyleOption
    @Binding var position: MapCameraPosition

    var body: some View {
        Map(position: $position) {
            ForEach(Array(track.polylines.enumerated()), id: \.offset) { _, coordinates in
                MapPolyline(coordinates: coordinates)
                    .stroke(.white, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
                MapPolyline(coordinates: coordinates)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            }

            if let start = track.start {
                Annotation("Start", coordinate: start, anchor: .center) {
                    EndpointBadge(systemImage: "play.fill", color: .green)
                }
            }
            if let finish = track.finish, track.stats.pointCount > 1 {
                Annotation("Finish", coordinate: finish, anchor: .center) {
                    EndpointBadge(systemImage: "flag.checkered", color: .red)
                }
            }

            ForEach(track.file.waypoints) { wp in
                Marker(wp.name ?? "Waypoint", systemImage: "mappin", coordinate: wp.coordinate)
                    .tint(.orange)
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
