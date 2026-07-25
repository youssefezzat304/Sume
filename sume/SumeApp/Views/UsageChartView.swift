import Charts
import SwiftUI

struct UsageChartView: View {
    let points: [DailyUsagePoint]

    var body: some View {
        GroupBox("Daily Usage") {
            Chart(entries) { entry in
                BarMark(
                    x: .value("Day", entry.dayStart, unit: .day),
                    y: .value("Bytes", entry.bytes)
                )
                .foregroundStyle(by: .value("Direction", entry.direction))
                .position(by: .value("Direction", entry.direction))
            }
            .chartForegroundStyleScale([
                "Download": Color.blue,
                "Upload": Color.orange,
            ])
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel {
                        if let bytes = value.as(Int64.self) {
                            Text(UsageFormatting.bytes(bytes))
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 7)) {
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel(format: .dateTime.month().day())
                }
            }
            .frame(height: 190)
            .padding(.top, 4)
        }
    }

    private var entries: [ChartEntry] {
        points.flatMap { point in
            [
                ChartEntry(
                    dayStart: point.dayStart,
                    direction: "Download",
                    bytes: point.downloadedBytes
                ),
                ChartEntry(
                    dayStart: point.dayStart,
                    direction: "Upload",
                    bytes: point.uploadedBytes
                ),
            ]
        }
    }
}

private struct ChartEntry: Identifiable {
    let dayStart: Date
    let direction: String
    let bytes: Int64

    var id: String {
        "\(dayStart.timeIntervalSinceReferenceDate)-\(direction)"
    }
}
