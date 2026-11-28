# GPX Viewer for Mac

A native SwiftUI app for macOS 14 (Sonoma) or later that opens GPX tracks and shows them on a map. No third-party dependencies.

![GPX Viewer showing the bundled sample track: sidebar library, map with waypoints, elevation profile and statistics inspector](docs/screenshot.png)

## Features

- **Sidebar library** with distance and date for each track. It has search, a right-click menu (Show in Finder, Move to Trash) and supports ⌫ to delete. A sample track is added on first launch.
- **Several tracks on one map**: ⌘-click or ⇧-click tracks in the sidebar (or ⌘A for all) to see them together, each in its own color. The inspector lists them with their colors and shows combined totals. Hover a track there to highlight it on the map, click it to zoom to it, or use the arrow to open it on its own. Opening or dropping several files at once also shows them together.
- **Opening files**: ⌘O or the + button, drag GPX files onto the window or the Dock icon, or double-click / "Open With" in Finder. The app registers itself for `.gpx` files.
- **Map** (MapKit): the track as a line, with start and finish badges and waypoint pins. Switch between Standard, Hybrid and Satellite in the toolbar, use the scope button to fit the track, and use the zoom, compass and 3D controls.
- **Elevation profile** (Swift Charts): hover over it and a marker follows along the map.
- **Inspector** (⌥⌘I): distance, total and moving time, average speed and pace, max speed, elevation gain and loss, highest and lowest point, and waypoints. Click a waypoint to fly to it. File details are shown too.
- **Settings** (⌘,): metric or imperial units, and the default map style.
- Reads GPX 1.0 and 1.1 tracks, routes and waypoints. Handles multiple segments, namespaced tags, CDATA and truncated files.

Opened files are copied into `~/Library/Application Support/GPX Viewer/Tracks` (inside the app's sandbox container when built with Xcode). The library keeps working if the original files move. Deleting a track moves only that copy to the Trash.

## Build and run

### Without Xcode (just the Command Line Tools)

```bash
./build.sh
```

```bash
open "build/GPX Viewer.app"
```

This produces a universal (Apple silicon + Intel), ad-hoc signed app in `build/`. Use `ARCHS=arm64 ./build.sh` for a faster Apple-silicon-only build.

To install it and make it the app that opens `.gpx` files when you double-click them:

```bash
./build.sh --install
```

This copies the app to `/Applications` (replacing an earlier GPX Viewer, but never a different app with the same name) and sets it as the default for `.gpx` files. Run it again after changing the code to update the installed copy.

### With Xcode

Open `GPXViewer.xcodeproj` and press ⌘R. This build is sandboxed and has hardened runtime. To share it with other Macs, choose your team under *Signing & Capabilities*, change the bundle ID from `com.example.GPXViewer`, then use Product › Archive and notarize.

If Xcode is installed but its license hasn't been accepted, every developer tool will refuse to run until you accept it:

```bash
sudo xcodebuild -license accept
```

## Layout

```
GPXViewer/
  GPXViewerApp.swift        App, menu commands, Settings, Finder "open" handling
  Model/
    GPXModels.swift         TrackPoint, GPXWaypoint, GPXTrack, GPXFile, UTType.gpx
    GPXParser.swift         XMLParser-based GPX reader
    TrackStats.swift        Distance, elevation, time and speed stats, elevation profile
    LoadedTrack.swift       Parsed file + map data for the detail view
    TrackLibrary.swift      Library folder, importing, open panel, summaries
  Views/
    ContentView.swift       Sidebar, drag and drop, Settings view
    TrackDetailView.swift   Map + chart + inspector + toolbar
    TrackMapView.swift      MapKit map with track overlay
    ElevationChartView.swift
    StatsGridView.swift
  Support/Units.swift       Metric/imperial formatting
  Assets.xcassets/          App icon (Xcode builds)
  PrivacyInfo.xcprivacy     Privacy manifest (App Store)
  Resources/                SampleTrack.gpx (synthetic sample loop),
                            GPXDocument.icns (Finder icon for .gpx files)
Config/                     Info.plist (exports the GPX file type), entitlements,
                            AppIcon.icns (build.sh), ExportOptions.plist (App Store upload)
build.sh                    swiftc build → build/GPX Viewer.app
tools/make-icon.sh          Regenerates the app and document icons
```

Any new file you add under `GPXViewer/` is picked up by Xcode and `build.sh` automatically.

## License

MIT. See [LICENSE](LICENSE).
