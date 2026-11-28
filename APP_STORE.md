# Publishing GPX Viewer to the Mac App Store

## Already done in the project

- App Sandbox, with read-only access to files you choose and network access for map tiles; hardened runtime
- App icon in an asset catalog, privacy manifest (`PrivacyInfo.xcprivacy`), and the export-compliance flag (no non-exempt encryption)
- Category Navigation, macOS 14 or later, universal binary (Apple silicon + Intel)
- Release build tested with Xcode 27.2 (unsigned, since no developer account is set up yet)
- `Config/ExportOptions.plist`, ready for uploading to App Store Connect

## Your steps (they need your Apple account)

1. **Join the Apple Developer Program** (US$99/year) at developer.apple.com/programs, if you haven't already.
2. **Sign in to Xcode**: Xcode › Settings › Accounts › **+** › Apple ID.
3. **Choose a name and bundle ID**:
   - App Store names must be unique, and "GPX Viewer" is probably taken. Ideas: *Trackview: GPX Viewer*, *GPX Lens*, *Route Peek*.
   - The bundle ID is permanent once the app is published, e.g. `com.yourname.gpxviewer`.
   - Tell me both, and I'll put them in the project along with your team.
4. **Privacy policy URL**: every app needs one, even one that collects nothing. It must be a public web page. A short page like "GPX Viewer does not collect, store or transmit any personal data. GPX files you open stay on your Mac." is enough.
5. **Support URL**: a public page or contact page for users.
6. **Create the app in App Store Connect** (appstoreconnect.apple.com): Apps › **+** › New App › macOS. Enter the name, primary language, bundle ID (it appears there after step 3 and the first signed build) and any SKU, e.g. `gpxviewer-mac`.
7. **Screenshots**: at least one, at exactly 1280×800, 1440×900, 2560×1600 or 2880×1800.

## Upload (I can run this once Xcode is signed in)

```bash
xcodebuild archive -project GPXViewer.xcodeproj -scheme GPXViewer -configuration Release -destination 'generic/platform=macOS' -archivePath build/GPXViewer.xcarchive -allowProvisioningUpdates
```

```bash
xcodebuild -exportArchive -archivePath build/GPXViewer.xcarchive -exportOptionsPlist Config/ExportOptions.plist -exportPath build/export -allowProvisioningUpdates
```

Or in Xcode: Product › Archive › Distribute App › App Store Connect › Upload.

## Then, in App Store Connect

- Choose the uploaded build for version 1.0. It takes a few minutes to finish processing.
- **App Privacy**: answer **Data Not Collected**. The app has no analytics, accounts or servers.
- Age rating questionnaire (everything "None"), price (Free or a tier), and availability.
- Paste in the listing below, add the screenshots, then **Submit for Review**. Review usually takes 1–3 days.

## Draft listing

**Subtitle** (30 characters max): `See GPS tracks on a map`

**Promotional text**: Open any GPX file and see your hike, ride or run on the map, with an elevation profile and full stats.

**Description**:

> GPX Viewer is a fast, simple way to look at GPX tracks on your Mac.
>
> Open a file, drag it into the window, or double-click it in Finder. Your route appears on Apple Maps, drawn from start to finish, with all its waypoints.
>
> • Standard, hybrid and satellite maps with 3D terrain
> • Elevation profile: move the pointer along it to follow the route on the map
> • Distance, total and moving time, average speed and pace, top speed
> • Elevation gain and loss, highest and lowest point
> • Waypoints with names and descriptions; click one to jump to it
> • Supports tracks, routes and waypoints from GPX 1.0 and 1.1 files, including multi-segment tracks
> • Metric or imperial units
> • Your library of tracks stays on your Mac. No account, no tracking, no data collected.

**Keywords** (100 characters max): `gpx,gps,track,route,hiking,cycling,running,elevation,map,waypoint,trail,viewer,outdoor`

**Category**: Navigation (secondary: Sports or Travel)
