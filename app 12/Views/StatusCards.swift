//
//  StatusCards.swift
//  MyApp
//
//  Created by MAY THU AUNG on 2026/10/11.
//

import SwiftUI
import SwiftData

// MARK: - 朝のレポート：正常 / 要注意

struct NightStatusCard: View {
    let status: NightStatus

    private var color: Color {
        switch status.level {
        case .calibrating: Theme.accentLight
        case .normal:      Theme.good
        case .caution:     Theme.warn
        }
    }

    private var icon: String {
        switch status.level {
        case .calibrating: "ruler"
        case .normal:      "checkmark.seal.fill"
        case .caution:     "exclamationmark.triangle.fill"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(status.title, systemImage: icon)
                .font(.headline)
                .foregroundStyle(color)
            ForEach(status.lines, id: \.self) { line in
                HStack(alignment: .top, spacing: 8) {
                    Circle().fill(color).frame(width: 6, height: 6).padding(.top, 6)
                    Text(line)
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if status.level == .caution {
                Text("このような夜が続く場合は、医療機関に相談してください。")
                    .font(.caption2)
                    .foregroundStyle(Theme.faint)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(color.opacity(0.5)))
    }
}

// MARK: - 履歴：週ごとのまとめ

struct WeeklySummarySection: View {
    @Environment(AuthStore.self) private var auth

    var body: some View {
        if let owner = auth.ownerID {
            WeeklySummaryList(owner: owner)
        }
    }
}

struct WeeklySummaryList: View {
    @Query private var weeks: [WeeklySummary]

    init(owner: String) {
        _weeks = Query(filter: #Predicate<WeeklySummary> { $0.owner == owner },
                       sort: \WeeklySummary.weekStart, order: .reverse)
    }

    var body: some View {
        Section {
            if weeks.isEmpty {
                Text("まだ週のまとめはありません")
                    .foregroundStyle(Theme.muted)
            }
            ForEach(weeks) { week in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(weekTitle(week.weekStart)).font(.subheadline.bold())
                        Spacer()
                        Text("\(week.nights)夜").font(.caption).foregroundStyle(Theme.muted)
                    }
                    Text("平均 \(SleepSession.hm(week.avgDuration)) · いびき \(Int(week.avgSnoreSeconds / 60))分 · 咳 \(String(format: "%.1f", week.avgCough))回")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                    if week.cautionNights > 0 {
                        Label("要注意の夜：\(week.cautionNights)夜", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(Theme.warn)
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            Text("週ごとのまとめ（1か月保存）")
        }
        .listRowBackground(Theme.card)
    }

    private func weekTitle(_ start: Date) -> String {
        let end = Calendar.current.date(byAdding: .day, value: 6, to: start) ?? start
        return "\(start.formatted(.dateTime.month().day()))〜\(end.formatted(.dateTime.month().day()))"
    }
}
