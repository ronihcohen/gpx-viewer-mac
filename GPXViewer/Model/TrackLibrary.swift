import Foundation
import Observation
import AppKit
import UniformTypeIdentifiers

/// Row data for the sidebar.
struct TrackSummary: Identifiable, Hashable, Sendable {
    let url: URL
    var id: URL { url }
    let title: String
    let distance: Double?
    let date: Date?
    let pointCount: Int
    let waypointCount: Int
    let isReadable: Bool
}

/// Keeps a copy of every opened GPX file in Application Support/GPX Viewer/Tracks,
/// so the library survives even if the original file is moved or deleted.
@MainActor
@Observable
final class TrackLibrary {
    static let shared = TrackLibrary()

    private(set) var items: [TrackSummary] = []
    private(set) var isLoading = false
    /// Set after files are opened, so the window can select the new tracks
    /// (several files opened together are shown together on the map).
    var requestedSelection: Set<URL>?
    /// Shown as an alert by the main window.
    var importError: String?

    let directory: URL

    init(directory: URL? = nil) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.directory = directory
            ?? support.appendingPathComponent("GPX Viewer", isDirectory: true)
                      .appendingPathComponent("Tracks", isDirectory: true)
        try? FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
        if directory == nil { installSampleIfNeeded() }
    }

    func reload() async {
        isLoading = true
        let dir = directory
        let summaries = await Task.detached(priority: .userInitiated) {
            TrackLibrary.scan(dir)
        }.value
        items = summaries
        isLoading = false
    }

    // MARK: Opening files

    func presentOpenPanel() {
        let panel = NSOpenPanel()
        panel.title = "Open GPX Files"
        panel.allowedContentTypes = [.gpx, .xml]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK { open(panel.urls) }
    }

    /// Imports files from the open panel, Finder, or drag and drop, then selects them.
    func open(_ urls: [URL]) {
        var imported: [URL] = []
        var failures: [String] = []
        for url in urls {
            do {
                imported.append(try importFile(from: url))
            } catch {
                failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
        if !failures.isEmpty { importError = failures.joined(separator: "\n") }
        guard !imported.isEmpty else { return }
        Task {
            await reload()
            requestedSelection = Set(imported)
        }
    }

    /// Copies a GPX file into the library and returns the stored copy's URL.
    /// Opening the same file twice reuses the existing copy.
    @discardableResult
    func importFile(from source: URL) throws -> URL {
        if source.deletingLastPathComponent().standardizedFileURL == directory.standardizedFileURL {
            return source // already in the library
        }

        let accessing = source.startAccessingSecurityScopedResource()
        defer { if accessing { source.stopAccessingSecurityScopedResource() } }

        let data = try Self.coordinatedRead(source)
        _ = try GPXParser.parse(data: data) // reject non-GPX files up front

        if let existing = existingCopy(of: data, named: source) { return existing }
        let destination = uniqueDestination(for: source)
        try data.write(to: destination, options: .atomic)
        return destination
    }

    /// Moves the library copy to the Trash (the original file is not touched).
    func delete(_ item: TrackSummary) {
        if (try? FileManager.default.trashItem(at: item.url, resultingItemURL: nil)) == nil {
            try? FileManager.default.removeItem(at: item.url)
        }
        items.removeAll { $0.url == item.url }
    }

    // MARK: Private

    nonisolated static func scan(_ dir: URL) -> [TrackSummary] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles])) ?? []
        return urls
            .filter { $0.pathExtension.lowercased() == "gpx" }
            // Rebuild from `dir` so URLs match the ones importFile returns
            // (the listing may spell the path differently, e.g. /private/var).
            .map { summarize(dir.appendingPathComponent($0.lastPathComponent)) }
            .sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }

    nonisolated static func summarize(_ url: URL) -> TrackSummary {
        let fallbackTitle = url.deletingPathExtension().lastPathComponent
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        guard let file = try? GPXParser.parse(url: url) else {
            return TrackSummary(url: url, title: fallbackTitle, distance: nil, date: modified,
                                pointCount: 0, waypointCount: 0, isReadable: false)
        }
        let stats = TrackStats(segments: file.segments)
        let title = file.name ?? file.tracks.first?.name ?? fallbackTitle
        return TrackSummary(url: url, title: title,
                            distance: stats.pointCount > 1 ? stats.distance : nil,
                            date: stats.startTime ?? file.time ?? modified,
                            pointCount: stats.pointCount,
                            waypointCount: file.waypoints.count,
                            isReadable: true)
    }

    private nonisolated static func coordinatedRead(_ url: URL) throws -> Data {
        var coordinationError: NSError?
        var result: Result<Data, Error> = .failure(CocoaError(.fileReadUnknown))
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readURL in
            result = Result { try Data(contentsOf: readURL) }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }

    private func baseName(for source: URL) -> String {
        let base = source.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        return base.isEmpty ? "Track" : base
    }

    /// A library file with the same name stem and identical contents, if any.
    private func existingCopy(of data: Data, named source: URL) -> URL? {
        let base = baseName(for: source)
        let candidates = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return candidates
            .map { directory.appendingPathComponent($0.lastPathComponent) }
            .first { url in
                let stem = url.deletingPathExtension().lastPathComponent
                return (stem == base || stem.hasPrefix(base + " ")) && (try? Data(contentsOf: url)) == data
            }
    }

    private func uniqueDestination(for source: URL) -> URL {
        let base = baseName(for: source)
        var candidate = directory.appendingPathComponent(base).appendingPathExtension("gpx")
        var n = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(base) \(n)").appendingPathExtension("gpx")
            n += 1
        }
        return candidate
    }

    private func installSampleIfNeeded() {
        let key = "didInstallSampleTrack"
        guard !UserDefaults.standard.bool(forKey: key),
              let sample = Bundle.main.url(forResource: "SampleTrack", withExtension: "gpx") else { return }
        let destination = directory.appendingPathComponent("Headlands Loop.gpx")
        try? FileManager.default.copyItem(at: sample, to: destination)
        UserDefaults.standard.set(true, forKey: key)
    }
}
