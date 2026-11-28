import SwiftUI

struct StatsGridView: View {
    let stats: TrackStats
    let units: UnitSystem

    private struct Tile: Identifiable {
        let id = UUID()
        let title: String
        let value: String
        let systemImage: String
        let color: Color
    }

    private var tiles: [Tile] {
        var t: [Tile] = []
        t.append(Tile(title: "Distance", value: units.distance(stats.distance),
                      systemImage: "point.topleft.down.to.point.bottomright.curvepath", color: .blue))
        if let duration = stats.duration {
            t.append(Tile(title: "Total Time", value: DurationFormat.string(duration),
                          systemImage: "clock", color: .indigo))
        }
        if stats.movingTime > 0 {
            t.append(Tile(title: "Moving Time", value: DurationFormat.string(stats.movingTime),
                          systemImage: "figure.walk.motion", color: .purple))
        }
        if let avg = stats.averageMovingSpeed {
            t.append(Tile(title: "Avg Speed", value: units.speed(avg),
                          systemImage: "speedometer", color: .teal))
            if let pace = units.pace(avg) {
                t.append(Tile(title: "Avg Pace", value: pace, systemImage: "stopwatch", color: .cyan))
            }
        }
        if let maxSpeed = stats.maxSpeed {
            t.append(Tile(title: "Max Speed", value: units.speed(maxSpeed),
                          systemImage: "hare", color: .mint))
        }
        if stats.maxElevation != nil {
            t.append(Tile(title: "Elevation Gain", value: units.elevation(stats.elevationGain),
                          systemImage: "arrow.up.right", color: .green))
            t.append(Tile(title: "Elevation Loss", value: units.elevation(stats.elevationLoss),
                          systemImage: "arrow.down.right", color: .orange))
        }
        if let maxE = stats.maxElevation, let minE = stats.minElevation {
            t.append(Tile(title: "Highest", value: units.elevation(maxE),
                          systemImage: "mountain.2", color: .brown))
            t.append(Tile(title: "Lowest", value: units.elevation(minE),
                          systemImage: "water.waves", color: .gray))
        }
        if let start = stats.startTime {
            t.append(Tile(title: "Started", value: start.formatted(date: .abbreviated, time: .shortened),
                          systemImage: "calendar", color: .pink))
        }
        return t
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(tiles) { tile in
                VStack(alignment: .leading, spacing: 6) {
                    Label(tile.title, systemImage: tile.systemImage)
                        .font(.caption)
                        .foregroundStyle(tile.color)
                    Text(tile.value)
                        .font(.body.weight(.semibold).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityElement(children: .combine)
            }
        }
    }
}
