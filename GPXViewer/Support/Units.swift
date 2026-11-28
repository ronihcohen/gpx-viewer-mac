import Foundation

enum UnitSystem: String, CaseIterable, Identifiable, Sendable {
    case metric, imperial

    var id: String { rawValue }

    var title: String {
        switch self {
        case .metric: return "Metric (km, m)"
        case .imperial: return "Imperial (mi, ft)"
        }
    }

    static var localeDefault: UnitSystem {
        Locale.current.measurementSystem == .metric ? .metric : .imperial
    }

    // MARK: Distance

    var distanceUnit: String { self == .metric ? "km" : "mi" }

    func distanceValue(_ meters: Double) -> Double {
        self == .metric ? meters / 1000 : meters / 1609.344
    }

    func meters(fromDistanceValue value: Double) -> Double {
        self == .metric ? value * 1000 : value * 1609.344
    }

    func distance(_ meters: Double) -> String {
        let v = distanceValue(meters)
        return "\(v.formatted(.number.precision(.fractionLength(v < 10 ? 2 : 1)))) \(distanceUnit)"
    }

    // MARK: Elevation

    var elevationUnit: String { self == .metric ? "m" : "ft" }

    func elevationValue(_ meters: Double) -> Double {
        self == .metric ? meters : meters * 3.28084
    }

    func elevation(_ meters: Double) -> String {
        "\(elevationValue(meters).formatted(.number.precision(.fractionLength(0)))) \(elevationUnit)"
    }

    // MARK: Speed

    func speed(_ metersPerSecond: Double) -> String {
        let v = self == .metric ? metersPerSecond * 3.6 : metersPerSecond * 2.236936
        return "\(v.formatted(.number.precision(.fractionLength(1)))) \(self == .metric ? "km/h" : "mph")"
    }

    /// Minutes per km / mile, as m:ss.
    func pace(_ metersPerSecond: Double) -> String? {
        guard metersPerSecond > 0 else { return nil }
        let secondsPerUnit = meters(fromDistanceValue: 1) / metersPerSecond
        guard secondsPerUnit < 3600 else { return nil }
        let total = Int(secondsPerUnit.rounded())
        return String(format: "%d:%02d /%@", total / 60, total % 60, distanceUnit)
    }
}

enum DurationFormat {
    static func string(_ interval: TimeInterval) -> String {
        let total = Int(interval.rounded())
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}
