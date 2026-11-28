import Foundation
import CoreLocation
import UniformTypeIdentifiers

extension UTType {
    /// GPS Exchange Format. Declared as an imported type in Info.plist.
    static let gpx = UTType(importedAs: "com.topografix.gpx", conformingTo: .xml)
}

struct TrackPoint: Identifiable, Hashable, Sendable {
    /// Unique, increasing index across the whole file.
    let id: Int
    let latitude: Double
    let longitude: Double
    let elevation: Double?
    let time: Date?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct GPXWaypoint: Identifiable, Hashable, Sendable {
    let id: Int
    let name: String?
    let description: String?
    let latitude: Double
    let longitude: Double
    let elevation: Double?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct GPXTrack: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable { case track, route }

    let id: Int
    let name: String?
    let kind: Kind
    let segments: [[TrackPoint]]
}

struct GPXFile: Sendable {
    var name: String?
    var description: String?
    var creator: String?
    var time: Date?
    var tracks: [GPXTrack] = []
    var waypoints: [GPXWaypoint] = []

    /// All non-empty segments of every track and route, in file order.
    var segments: [[TrackPoint]] {
        tracks.flatMap(\.segments).filter { !$0.isEmpty }
    }

    var allPoints: [TrackPoint] { segments.flatMap { $0 } }

    var isEmpty: Bool { segments.isEmpty && waypoints.isEmpty }
}
