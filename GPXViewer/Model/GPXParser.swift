import Foundation

enum GPXParseError: LocalizedError {
    case notGPX
    case malformed(String?)
    case noData

    var errorDescription: String? {
        switch self {
        case .notGPX:
            return "This file isn't a GPX file."
        case .malformed(let detail):
            return "The GPX file is damaged" + (detail.map { ": \($0)" } ?? ".")
        case .noData:
            return "The GPX file has no tracks, routes or waypoints."
        }
    }
}

/// Streaming GPX 1.0 / 1.1 parser built on `XMLParser`.
/// Reads tracks (`trk`/`trkseg`/`trkpt`), routes (`rte`/`rtept`) and waypoints (`wpt`).
final class GPXParser: NSObject, XMLParserDelegate {

    static func parse(url: URL) throws -> GPXFile {
        try parse(data: Data(contentsOf: url))
    }

    static func parse(data: Data) throws -> GPXFile {
        let handler = GPXParser()
        let parser = XMLParser(data: data)
        parser.shouldProcessNamespaces = true
        parser.delegate = handler
        let succeeded = parser.parse()

        guard handler.sawGPXRoot else { throw GPXParseError.notGPX }
        // Keep whatever was read before a late error (e.g. a truncated file),
        // but fail if nothing usable came out.
        if !succeeded { handler.finishInterruptedTrack() }
        if !succeeded && handler.result.isEmpty {
            throw GPXParseError.malformed(parser.parserError?.localizedDescription)
        }
        guard !handler.result.isEmpty else { throw GPXParseError.noData }
        return handler.result
    }

    // MARK: - State

    private var result = GPXFile()
    private var sawGPXRoot = false
    private var stack: [String] = []
    private var text = ""

    private var trackName: String?
    private var trackSegments: [[TrackPoint]] = []
    private var currentSegment: [TrackPoint] = []

    private var pointLat: Double?
    private var pointLon: Double?
    private var pointEle: Double?
    private var pointTime: Date?
    private var pointName: String?
    private var pointDesc: String?

    private var nextPointID = 0
    private var nextTrackID = 0
    private var nextWaypointID = 0

    private static let pointElements: Set<String> = ["trkpt", "rtept", "wpt"]
    private static let fileInfoElements: Set<String> = ["metadata", "gpx"]

    // MARK: - XMLParserDelegate

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes: [String: String] = [:]) {
        stack.append(elementName)
        text = ""

        switch elementName {
        case "gpx" where stack.count == 1:
            sawGPXRoot = true
            result.creator = attributes["creator"]
        case "trk", "rte":
            trackName = nil
            trackSegments = []
            currentSegment = []
        case "trkseg":
            currentSegment = []
        case "trkpt", "rtept", "wpt":
            pointLat = attributes["lat"].flatMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            pointLon = attributes["lon"].flatMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            pointEle = nil
            pointTime = nil
            pointName = nil
            pointDesc = nil
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        text += String(decoding: CDATABlock, as: UTF8.self)
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        if !stack.isEmpty { stack.removeLast() }
        let parent = stack.last ?? ""
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let nonEmpty = value.isEmpty ? nil : value
        text = ""

        switch elementName {
        case "ele":
            if Self.pointElements.contains(parent) { pointEle = Double(value) }
        case "time":
            if Self.pointElements.contains(parent) {
                pointTime = GPXDate.parse(value)
            } else if Self.fileInfoElements.contains(parent) {
                result.time = GPXDate.parse(value)
            }
        case "name":
            if parent == "trk" || parent == "rte" {
                trackName = nonEmpty
            } else if Self.pointElements.contains(parent) {
                pointName = nonEmpty
            } else if Self.fileInfoElements.contains(parent) {
                result.name = nonEmpty
            }
        case "desc":
            if Self.pointElements.contains(parent) {
                pointDesc = nonEmpty
            } else if Self.fileInfoElements.contains(parent) {
                result.description = nonEmpty
            }
        case "trkpt", "rtept":
            if let point = makePoint() { currentSegment.append(point) }
        case "trkseg":
            flushSegment()
        case "trk":
            finishTrack(kind: .track)
        case "rte":
            finishTrack(kind: .route)
        case "wpt":
            if let lat = pointLat, let lon = pointLon, Self.isValid(lat: lat, lon: lon) {
                result.waypoints.append(GPXWaypoint(
                    id: nextWaypointID, name: pointName, description: pointDesc,
                    latitude: lat, longitude: lon, elevation: pointEle))
                nextWaypointID += 1
            }
        default:
            break
        }
    }

    // MARK: - Helpers

    private func makePoint() -> TrackPoint? {
        guard let lat = pointLat, let lon = pointLon, Self.isValid(lat: lat, lon: lon) else { return nil }
        defer { nextPointID += 1 }
        return TrackPoint(id: nextPointID, latitude: lat, longitude: lon, elevation: pointEle, time: pointTime)
    }

    private func flushSegment() {
        if !currentSegment.isEmpty { trackSegments.append(currentSegment) }
        currentSegment = []
    }

    private func finishTrack(kind: GPXTrack.Kind) {
        flushSegment() // route points, or track points outside a <trkseg>
        if !trackSegments.isEmpty {
            result.tracks.append(GPXTrack(id: nextTrackID, name: trackName, kind: kind, segments: trackSegments))
            nextTrackID += 1
        }
        trackSegments = []
        trackName = nil
    }

    /// Saves the track or route that was open when parsing stopped early.
    private func finishInterruptedTrack() {
        if stack.contains("rte") {
            finishTrack(kind: .route)
        } else if stack.contains("trk") {
            finishTrack(kind: .track)
        }
    }

    private static func isValid(lat: Double, lon: Double) -> Bool {
        (-90...90).contains(lat) && (-180...180).contains(lon)
    }
}

enum GPXDate {
    private static let internet: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    private static let fractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    /// Some exporters omit the time zone; GPX times are UTC by spec.
    private static let noZone: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return f
    }()

    static func parse(_ string: String) -> Date? {
        guard !string.isEmpty else { return nil }
        if let d = internet.date(from: string) ?? fractional.date(from: string) { return d }
        let trimmed = string.split(separator: ".").first.map(String.init) ?? string
        return noZone.date(from: trimmed)
    }
}
