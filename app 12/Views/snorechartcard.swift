import SwiftUI
import Charts

// MARK: - 一晩のようす（いびきの波グラフ ＋ 咳・呼吸の点）

struct SnoreChartCard: View {
    let session: SleepSession

    private struct Point: Identifiable {
        let id = UUID()
        let time: Date
        let value: Double      // その時間帯にいびきをしていた割合 (0〜100%)
    }

    private struct Mark: Identifiable {
        let id = UUID()
        let time: Date
        let kind: String       // "咳" または "呼吸"
    }

    // グラフの横軸（記録の開始〜終了）
    private var range: ClosedRange<Date> {
        let end = max(session.endDate ?? .now, session.startDate.addingTimeInterval(60))
        return session.startDate...end
    }

    // 一晩を約40区間に分けて、区間ごとのいびきの割合を計算
    private var points: [Point] {
        let start = range.lowerBound
        let total = range.upperBound.timeIntervalSince(start)
        let step = max(5, total / 40)
        let count = max(1, Int((total / step).rounded(.up)))
        let snores = session.events.filter { $0.label == SoundKind.snoring.rawValue }

        var result = [Point(time: start, value: 0)]
        for i in 0..<count {
            let bStart = start.addingTimeInterval(Double(i) * step)
            let bEnd = bStart.addingTimeInterval(step)
            var seconds = 0.0
            for e in snores {
                let eEnd = e.startDate.addingTimeInterval(max(e.duration, 1))
                let overlap = min(eEnd, bEnd).timeIntervalSince(max(e.startDate, bStart))
                if overlap > 0 { seconds += overlap }
            }
            let mid = min(bStart.addingTimeInterval(step / 2), range.upperBound)
            result.append(Point(time: mid, value: min(100, seconds / step * 100)))
        }
        result.append(Point(time: range.upperBound, value: 0))
        return result
    }

    // 咳・あえぎ呼吸は点で表示
    private var marks: [Mark] {
        session.events.compactMap { e -> Mark? in
            if e.label == SoundKind.cough.rawValue {
                return Mark(time: e.startDate, kind: "咳")
            } else if e.label == SoundKind.gasp.rawValue {
                return Mark(time: e.startDate, kind: "呼吸")
            } else {
                return nil
            }
        }
    }

    // いびきが一番多かった時間
    private var peakText: String? {
        guard let peak = points.max(by: { $0.value < $1.value }), peak.value > 0 else { return nil }
        return "いびきが多かった時間：\(peak.time.formatted(date: .omitted, time: .shortened))ごろ"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("一晩のようす").font(.headline)
                Spacer()
                legend("いびき", Theme.snore)
                legend("咳", Theme.cough)
                legend("呼吸", Theme.breath)
            }

            if session.events.isEmpty {
                Text("記録された音はありませんでした。静かな夜でした。")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            } else {
                // いびきの波
                Chart {
                    ForEach(points) { p in
                        AreaMark(
                            x: .value("時刻", p.time),
                            y: .value("いびき", p.value)
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Theme.snore.opacity(0.55), Theme.snore.opacity(0.02)],
                                startPoint: .top, endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("時刻", p.time),
                            y: .value("いびき", p.value)
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(Theme.snore)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    }
                }
                .chartXScale(domain: range)
                .chartYScale(domain: 0...100)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [0, 50, 100]) { value in
                        AxisGridLine().foregroundStyle(Theme.border)
                        AxisValueLabel {
                            if let n = value.as(Int.self) {
                                Text(n == 0 ? "静か" : n == 50 ? "中" : "多い")
                                    .font(.caption2)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine().foregroundStyle(Theme.border)
                        AxisValueLabel(format: .dateTime.hour().minute())
                            .foregroundStyle(Theme.muted)
                    }
                }
                .frame(height: 170)

                // 咳・呼吸の変化（点）
                if !marks.isEmpty {
                    Chart(marks) { m in
                        PointMark(
                            x: .value("時刻", m.time),
                            y: .value("種類", m.kind)
                        )
                        .foregroundStyle(by: .value("種類", m.kind))
                        .symbolSize(70)
                    }
                    .chartForegroundStyleScale(["咳": Theme.cough, "呼吸": Theme.breath])
                    .chartLegend(.hidden)
                    .chartXScale(domain: range)
                    .chartXAxis(.hidden)
                    .chartYAxis {
                        AxisMarks(position: .leading) { _ in
                            AxisValueLabel().foregroundStyle(Theme.muted)
                        }
                    }
                    .frame(height: 56)
                }

                if let peakText {
                    Label(peakText, systemImage: "waveform.path.ecg")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }
        }
        .card()
    }

    private func legend(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).font(.caption2).foregroundStyle(Theme.muted)
        }
    }
}
