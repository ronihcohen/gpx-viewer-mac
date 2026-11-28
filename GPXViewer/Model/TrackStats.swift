import Foundation
import CoreLocation

/// One sample of the elevation profile: elevation at a cumulative distance along the track.
struct ProfilePoint: Identifiable, Hashable, Sendable {
    let id: Int            // TrackPoint.id
    let distance: Double   // meters from start
    let elevation: Double  // meters
    let latitude: Double
    let longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct TrackStats: Sendable {
    /// Ignore elevation changes smaller than this, to filter GPS noise.
    static let elevationThreshold = 3.0
    /// Below this speed (m/s) a point-to-point step counts as stopped.
    static let movingSpeedThreshold = 0.5
    /// Gaps longer than this (s) are treated as pauses, not movement.
    static let maxMovingGap: TimeInterval = 300
    /// Speeds are measured over at least this window (s) to smooth GPS jitter.
    static let speedWindow: TimeInterval = 10

    private(set) var distance: Double = 0
    private(set) var elevationGain: Double = 0
    private(set) var elevationLoss: Double = 0
    private(set) var minElevation: Double?
    private(set) var maxElevation: Double?
    private(set) var startTime: Date?
    private(set) var endTime: Date?
    private(set) var movingTime: TimeInterval = 0
    private(set) var maxSpeed: Double?
    private(set) var pointCount = 0
    private(set) var segmentCount = 0
    /// Elevation profile (only points that have elevation), ordered by distance.
    private(set) var profile: [ProfilePoint] = []

    var duration: TimeInterval? {
        guard let s = startTime, let e = endTime, e > s else { return nil }
        return e.timeIntervalSince(s)
    }

    var averageMovingSpeed: Double? {
        movingTime > 0 ? distance / movingTime : nil
    }

    init(segments: [[TrackPoint]]) {
        var cumulative = 0.0

        for segment in segments where !segment.isEmpty {
            segmentCount += 1
            pointCount += segment.count

            var segmentDistances: [Double] = []
            segmentDistances.reserveCapacity(segment.count)
            var referenceElevation: Double?
            var windowStart = 0

            for (i, point) in segment.enumerated() {
                if i > 0 {
                    let previous = segment[i - 1]
                    let step = Self.haversine(previous, point)
                    cumulative += step

                    if let t0 = previous.time, let t1 = point.time {
                        let dt = t1.timeIntervalSince(t0)
                        if dt > 0, dt <= Self.maxMovingGap, step / dt >= Self.movingSpeedThreshold {
                            movingTime += dt
                        }
                    }
                }
                segmentDistances.append(cumulative)

                // Elevation: min/max, hysteresis-filtered gain/loss, profile.
                if let ele = point.elevation {
                    minElevation = min(minElevation ?? ele, ele)
                    maxElevation = max(maxElevation ?? ele, ele)
                    if let ref = referenceElevation {
                        let diff = ele - ref
                        if diff >= Self.elevationThreshold {
                            elevationGain += diff
                            referenceElevation = ele
                        } else if diff <= -Self.elevationThreshold {
                            elevationLoss -= diff
                            referenceElevation = ele
                        }
                    } else {
                        referenceElevation = ele
                    }
                    profile.append(ProfilePoint(id: point.id, distance: cumulative, elevation: ele,
                                                latitude: point.latitude, longitude: point.longitude))
                }

                // Time range and windowed speed.
                if let t = point.time {
                    if startTime.map({ t < $0 }) ?? true { startTime = t }
                    if endTime.map({ t > $0 }) ?? true { endTime = t }

                    while windowStart + 1 < i,
                          let next = segment[windowStart + 1].time,
                          t.timeIntervalSince(next) >= Self.speedWindow {
                        windowStart += 1
                    }
                    if windowStart < i, let tStart = segment[windowStart].time {
                        let dt = t.timeIntervalSince(tStart)
                        if dt >= Self.speedWindow, dt <= 120 {
                            let speed = (segmentDistances[i] - segmentDistances[windowStart]) / dt
                            if speed < 150 { maxSpeed = max(maxSpeed ?? 0, speed) } // drop GPS glitches
                        }
                    }
                }
            }
            distance = cumulative
        }
    }

    /// Great-circle distance in meters.
    static func haversine(_ a: TrackPoint, _ b: TrackPoint) -> Double {
        let r = 6_371_008.8
        let lat1 = a.latitude * .pi / 180, lat2 = b.latitude * .pi / 180
        let dLat = lat2 - lat1
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * asin(min(1, sqrt(h)))
    }
}

extension Array where Element == ProfilePoint {
    /// Point closest to `distance` (meters). Requires ascending distances.
    func nearest(toDistance distance: Double) -> ProfilePoint? {
        guard !isEmpty else { return nil }
        var low = 0, high = count - 1
        while low < high {
            let mid = (low + high) / 2
            if self[mid].distance < distance { low = mid + 1 } else { high = mid }
        }
        if low > 0, abs(self[low - 1].distance - distance) < abs(self[low].distance - distance) {
            return self[low - 1]
        }
        return self[low]
    }

    /// Evenly thinned copy for charting, always keeping the last point.
    func downsampled(to maxCount: Int) -> [ProfilePoint] {
        guard count > maxCount, maxCount > 1 else { return self }
        let step = Double(count - 1) / Double(maxCount - 1)
        return (0..<maxCount).map { self[Int((Double($0) * step).rounded())] }
    }
}
