import Foundation
import MapKit

/// A parsed GPX file plus everything the detail screen derives from it.
struct LoadedTrack: @unchecked Sendable {
    let file: GPXFile
    let stats: TrackStats
    let polylines: [[CLLocationCoordinate2D]]
    let start: CLLocationCoordinate2D?
    let finish: CLLocationCoordinate2D?
    /// Map rect that fits every point and waypoint, with some padding.
    let fitRect: MKMapRect

    init(file: GPXFile) {
        self.file = file
        let segments = file.segments
        stats = TrackStats(segments: segments)
        polylines = segments.map { $0.map(\.coordinate) }
        start = segments.first?.first?.coordinate
        finish = segments.last?.last?.coordinate

        let coords = polylines.flatMap { $0 } + file.waypoints.map(\.coordinate)
        fitRect = Self.rect(fitting: coords)
    }

    static func load(url: URL) async throws -> LoadedTrack {
        try await Task.detached(priority: .userInitiated) {
            LoadedTrack(file: try GPXParser.parse(url: url))
        }.value
    }

    private static func rect(fitting coords: [CLLocationCoordinate2D]) -> MKMapRect {
        guard let first = coords.first else { return .world }
        var minX = MKMapPoint(first).x, maxX = minX
        var minY = MKMapPoint(first).y, maxY = minY
        for c in coords.dropFirst() {
            let p = MKMapPoint(c)
            minX = min(minX, p.x); maxX = max(maxX, p.x)
            minY = min(minY, p.y); maxY = max(maxY, p.y)
        }
        // At least ~500 m across so a single waypoint isn't zoomed to the max.
        let minimumSide = 500 * MKMapPointsPerMeterAtLatitude(first.latitude)
        let width = max(maxX - minX, minimumSide)
        let height = max(maxY - minY, minimumSide)
        let rect = MKMapRect(x: (minX + maxX - width) / 2, y: (minY + maxY - height) / 2,
                             width: width, height: height)
        return rect.insetBy(dx: -width * 0.15, dy: -height * 0.15)
    }
}
