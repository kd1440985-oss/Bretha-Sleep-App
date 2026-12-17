import SwiftUI
import SwiftData
import Charts

// MARK: - 分析（生活習慣との関係）

struct InsightsView: View {
    @Query private var sessions: [SleepSession]
    @State private var range = 7

    init(owner: String) {
        _sessions = Query(filter: #Predicate<SleepSession> { $0.owner == owner },
                          sort: \SleepSession.startDate)
    }

    private var nights: [SleepSession] {
        let from = Calendar.current.date(byAdding: .day, value: -range, to: .now) ?? .distantPast
        return sessions.filter { $0.isFinished && $0.startDate >= from }
    }

    private var averageSnoreMinutes: Double? {
        guard !nights.isEmpty else { return nil }
        let total = nights.map { SleepAnalyzer.summarize($0).snoreSeconds / 60 }.reduce(0, +)
        return total / Double(nights.count)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Picker("期間", selection: $range) {
                        Text("7日間").tag(7)
                        Text("30日間").tag(30)
                    }
                    .pickerStyle(.segmented)

                    // いびき時間のグラフ
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("いびき時間").font(.headline)
                            Spacer()
                            if let avg = averageSnoreMinutes {
                                Text("平均 \(Int(avg))分").font(.caption).foregroundStyle(Theme.muted)
                            }
                        }
                        if nights.isEmpty {
                            Text("この期間の記録はまだありません")
                                .font(.footnote)
                                .foregroundStyle(Theme.muted)
                        } else {
                            Chart {
                                ForEach(nights) { night in
                                    BarMark(
                                        x: .value("日付", night.startDate, unit: .day),
                                        y: .value("いびき（分）", SleepAnalyzer.summarize(night).snoreSeconds / 60)
                                    )
                                    .foregroundStyle(Theme.snore)
                                    .cornerRadius(4)
                                }
                                if let avg = averageSnoreMinutes {
                                    RuleMark(y: .value("平均", avg))
                                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                                        .foregroundStyle(Theme.accentLight)
                                }
                            }
                            .frame(height: 180)
                            Text("点線 = この期間の平均")
                                .font(.caption2)
                                .foregroundStyle(Theme.faint)
                        }
                    }
                    .card()

                    // 生活習慣との関係
                    VStack(alignment: .leading, spacing: 12) {
                        Text("生活習慣との関係").font(.headline)
                        Text("おやすみ前チェックの記録から、いびきの増え方を計算します")
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                        HStack(spacing: 8) {
                            lifestyleTile("お酒の夜",
                                          SleepAnalyzer.snoreDifference(nights) { $0.alcoholItem != .nothing })
                            lifestyleTile("重い食事",
                                          SleepAnalyzer.snoreDifference(nights) { $0.mealItem == .heavy })
                            lifestyleTile("横向き寝",
                                          SleepAnalyzer.snoreDifference(nights) { $0.postureItem == .side })
                        }
                        Text("それぞれ「あり」と「なし」の夜が2夜以上そろうと表示されます。")
                            .font(.caption2)
                            .foregroundStyle(Theme.faint)
                    }
                    .card()
                }
                .padding(20)
            }
            .background(NightBackground())
            .foregroundStyle(Theme.text)
            .navigationTitle("分析")
        }
    }

    private func lifestyleTile(_ title: String, _ difference: Double?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption)
            if let difference {
                let percent = Int((difference * 100).rounded())
                Text(percent >= 0 ? "+\(percent)%" : "−\(abs(percent))%")
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundStyle(percent > 0 ? Theme.warn : Theme.good)
                Text("いびき").font(.caption2).foregroundStyle(Theme.faint)
            } else {
                Text("データ不足")
                    .font(.footnote)
                    .foregroundStyle(Theme.faint)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card2, in: RoundedRectangle(cornerRadius: 14))
    }
}
