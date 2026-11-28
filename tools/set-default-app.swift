// Makes the given app the default for opening .gpx files on this Mac.
// Usage: set-default-app "/Applications/GPX Viewer.app"
import AppKit
import UniformTypeIdentifiers

guard CommandLine.arguments.count > 1 else {
    FileHandle.standardError.write("usage: set-default-app <path to .app>\n".data(using: .utf8)!)
    exit(64)
}
let app = URL(fileURLWithPath: CommandLine.arguments[1])

// The declared GPX type, plus whatever identifier the system maps ".gpx" to
// (another installed app may declare its own).
var identifiers: Set<String> = ["com.topografix.gpx"]
if let byExtension = UTType(filenameExtension: "gpx") { identifiers.insert(byExtension.identifier) }

let workspace = NSWorkspace.shared
let group = DispatchGroup()
var failed = false

for id in identifiers.sorted() {
    guard let type = UTType(id) else { continue }
    group.enter()
    workspace.setDefaultApplication(at: app, toOpen: type) { error in
        if let error {
            print("  \(id): failed (\(error.localizedDescription))")
            failed = true
        } else {
            print("  \(id): \(workspace.urlForApplication(toOpen: type)?.lastPathComponent ?? "?")")
        }
        group.leave()
    }
}

group.notify(queue: .main) { exit(failed ? 1 : 0) }
dispatchMain()
