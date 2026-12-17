import SwiftUI
import SwiftData

// MARK: - 履歴（日付ごと）

struct HistoryView: View {
    @Environment(\.modelContext) private var context
    @Query private var sessions: [SleepSession]
    @State private var range = 7

    init(owner: String) {
        _sessions = Query(filter: #Predicate<SleepSession> { $0.owner == owner },
                          sort: \SleepSession.startDate, order: .reverse)
    }

    private var nights: [SleepSession] {
        let from = Calendar.current.date(byAdding: .day, value: -range, to: .now) ?? .distantPast
        return sessions.filter { $0.isFinished && $0.startDate >= from }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("期間", selection: $range) {
                        Text("7日間").tag(7)
                        Text("30日間").tag(30)
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section {
                    if nights.isEmpty {
                        Text("この期間の記録はありません")
                            .foregroundStyle(Theme.muted)
                    }
                    ForEach(nights) { night in
                        NavigationLink {
                            ReportView(session: night)
                        } label: {
                            HistoryRow(session: night)
                        }
                    }
                    .onDelete { offsets in
                        offsets.map { nights[$0] }.forEach(context.delete)
                        try? context.save()
                    }
                }
                .listRowBackground(Theme.card)

                WeeklySummarySection()
                Section {
                    Text("記録は\(AppSettings.retentionDays)日後に自動で削除されます。左にスワイプすると1件ずつ削除できます。音声そのものは保存していません。")
                        .font(.caption)
                        .foregroundStyle(Theme.faint)
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .background(NightBackground())
            .navigationTitle("履歴")
        }
    }
}

struct HistoryRow: View {
    let session: SleepSession

    var body: some View {
        let s = SleepAnalyzer.summarize(session)
        HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text(session.startDate.formatted(.dateTime.day()))
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                Text(session.startDate.formatted(.dateTime.weekday(.abbreviated)))
                    .font(.caption2)
                    .foregroundStyle(Theme.muted)
            }
            .frame(width: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(session.startDate.formatted(.dateTime.month().day())) · \(SleepSession.hm(s.duration))")
                    .font(.subheadline.bold())
                Text("いびき \(Int(s.snoreSeconds / 60))分 · 咳 \(s.coughCount)回 · 呼吸の変化 \(s.breathingChanges)回")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 4)
    }
}
