import SwiftUI
import Charts

/// Elevation vs. distance. Hover over the chart to scrub; the hovered
/// point is shared with the map through `selection`.
struct ElevationChartView: View {
    let profile: [ProfilePoint]
    let units: UnitSystem
    @Binding var selection: ProfilePoint?

    private var chartPoints: [ProfilePoint] { profile.downsampled(to: 1200) }

    private var yDomain: ClosedRange<Double> {
        let values = profile.map { units.elevationValue($0.elevation) }
        let lo = values.min() ?? 0, hi = values.max() ?? 1
        let pad = max((hi - lo) * 0.1, 5)
        return (lo - pad)...(hi + pad)
    }

    var body: some View {
        let domain = yDomain
        Chart {
            ForEach(chartPoints) { p in
                AreaMark(x: .value("Distance", units.distanceValue(p.distance)),
                         yStart: .value("Base", domain.lowerBound),
                         yEnd: .value("Elevation", units.elevationValue(p.elevation)))
                    .foregroundStyle(LinearGradient(colors: [Color.accentColor.opacity(0.35),
                                                             Color.accentColor.opacity(0.04)],
                                                    startPoint: .top, endPoint: .bottom))

                LineMark(x: .value("Distance", units.distanceValue(p.distance)),
                         y: .value("Elevation", units.elevationValue(p.elevation)))
                    .foregroundStyle(Color.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }

            if let selection {
                let x = units.distanceValue(selection.distance)
                RuleMark(x: .value("Selected", x))
                    .foregroundStyle(.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .annotation(position: .top, spacing: 2,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        HStack(spacing: 6) {
                            Text(units.elevation(selection.elevation)).font(.caption.bold())
                            Text(units.distance(selection.distance)).font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 5))
                    }
                PointMark(x: .value("Selected", x),
                          y: .value("Elevation", units.elevationValue(selection.elevation)))
                    .foregroundStyle(Color.accentColor)
                    .symbolSize(50)
            }
        }
        .chartYScale(domain: domain)
        .chartXScale(domain: 0...max(units.distanceValue(profile.last?.distance ?? 1), 0.001))
        .chartXAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let v = value.as(Double.self) { Text("\(v.formatted()) \(units.distanceUnit)") }
                }
            }
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let v = value.as(Double.self) { Text("\(Int(v)) \(units.elevationUnit)") }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            guard let plotFrame = proxy.plotFrame else { return }
                            let x = location.x - geometry[plotFrame].origin.x
                            if let value: Double = proxy.value(atX: x) {
                                selection = profile.nearest(toDistance: units.meters(fromDistanceValue: value))
                            }
                        case .ended:
                            selection = nil
                        }
                    }
            }
        }
        .accessibilityLabel("Elevation profile")
    }
}
