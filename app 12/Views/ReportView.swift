import SwiftUI
import SwiftData
import Charts

// MARK: - 朝のレポート

struct ReportView: View {
    let session: SleepSession
    @Query private var history: [SleepSession]

    init(session: SleepSession) {
        self.session = session
        let owner = session.owner
        _history = Query(filter: #Predicate<SleepSession> { $0.owner == owner },
                         sort: \SleepSession.startDate, order: .reverse)
    }

    var body: some View {
        let a = SleepAnalyzer.analyze(session, history: history)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 日付
                HStack {
                    Image(systemName: "sun.max.fill").foregroundStyle(Color(hex: 0xFCD34D))
                    Text(dateRangeText).font(.subheadline).foregroundStyle(Theme.muted)
                }

                NightStatusCard(status: NightStatus.evaluate(session, analysis: a))// ひとこと
                VStack(alignment: .leading, spacing: 8) {
                    Text(a.headline).font(.headline)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("記録時間").font(.caption).foregroundStyle(Theme.muted)
                            Text(SleepSession.hm(a.summary.duration))
                                .font(.system(size: 30, weight: .semibold, design: .rounded))
                        }
                        Spacer()
                        if let change = a.snoreChange {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("いびき（いつもと比べて）").font(.caption).foregroundStyle(Theme.muted)
                                Text(changeText(change))
                                    .font(.headline)
                                    .foregroundStyle(change > 0.2 ? Theme.warn : Theme.good)
                            }
                        }
                    }
                }
                .card(highlight: true)

                // 数字
                HStack(spacing: 8) {
                    StatTile(title: "いびき", value: "\(Int(a.summary.snoreSeconds / 60))", unit: "分",
                             color: Theme.accentLight, caption: "\(a.summary.snoreCount)回")
                    StatTile(title: "呼吸の変化", value: "\(a.summary.breathingChanges)", unit: "回",
                             color: Theme.breath, caption: "無音→あえぎ")
                    StatTile(title: "咳", value: "\(a.summary.coughCount)", unit: "回",
                             color: Theme.warn, caption: a.baseline.map { "いつも \($0.coughCount)回" })
                }

                // 一晩のようす
                SnoreChartCard(session: session)
                // 昨夜のメモ
                VStack(alignment: .leading, spacing: 10) {
                    Text("昨夜のメモ").font(.headline)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 6)], alignment: .leading, spacing: 6) {
                        ForEach(session.checkInTags, id: \.self) { tag in
                            Text(tag)
                                .font(.caption)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Theme.card2, in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    if !session.note.isEmpty {
                        Text(session.note).font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
                .card()

                // 健康アドバイス
                VStack(alignment: .leading, spacing: 10) {
                    Label("眠りのアドバイス", systemImage: "sparkles")
                        .font(.headline)
                        .foregroundStyle(Theme.accentLight)
                    ForEach(a.advice) { item in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: item.icon)
                                .font(.system(size: 18))
                                .foregroundStyle(item.important ? Theme.breath : Theme.accentLight)
                                .frame(width: 36, height: 36)
                                .background(Theme.card2, in: Circle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title).font(.subheadline.bold())
                                Text(item.message)
                                    .font(.footnote)
                                    .foregroundStyle(Theme.text.opacity(0.85))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(item.important ? Theme.breath.opacity(0.12) : Theme.accent.opacity(0.12),
                                    in: RoundedRectangle(cornerRadius: 14))
                    }
                }
                .card(highlight: true)

                Text("※ このアプリは医療機器ではなく、病気の診断はできません。気になる症状が続く場合は医療機関に相談してください。")
                    .font(.caption2)
                    .foregroundStyle(Theme.faint)
            }
            .padding(20)
        }
        .background(NightBackground())
        .foregroundStyle(Theme.text)
        .navigationTitle("朝のレポート")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var dateRangeText: String {
        let day = session.startDate.formatted(.dateTime.month().day().weekday())
        let start = session.startDate.formatted(date: .omitted, time: .shortened)
        let end = session.endDate?.formatted(date: .omitted, time: .shortened) ?? "—"
        return "\(day)  \(start) – \(end)"
    }

    private func changeText(_ change: Double) -> String {
        let percent = Int((abs(change) * 100).rounded())
        if change > 0.2 { return "↑ \(percent)% 多め" }
        if change < -0.2 { return "↓ \(percent)% 少なめ" }
        return "いつもどおり"
    }
}
