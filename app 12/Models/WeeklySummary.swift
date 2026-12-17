//
//  WeeklySummary.swift
//  MyApp
//
//  Created by MAY THU AUNG on 2026/10/11.
//
import Foundation
import SwiftData

// MARK: - 週ごとのまとめ（1か月で自動削除）

@Model
final class WeeklySummary {
    var owner: String = "guest"
    var weekStart: Date = Date.now        // 月曜日
    var nights: Int = 0
    var avgDuration: Double = 0           // 秒
    var avgSnoreSeconds: Double = 0
    var avgCough: Double = 0
    var avgBreathingChanges: Double = 0
    var cautionNights: Int = 0            // 要注意だった夜の数

    init(owner: String, weekStart: Date) {
        self.owner = owner
        self.weekStart = weekStart
    }
}

enum WeeklyStore {
    /// その夜が属する週の月曜日（深夜0〜6時に寝た夜は前日の夜として数える）
    static func weekStart(_ date: Date) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let night = date.addingTimeInterval(-6 * 3600)
        return cal.dateInterval(of: .weekOfYear, for: night)?.start ?? cal.startOfDay(for: night)
    }

    /// 計測が終わった夜を、その週のまとめに加える
    static func record(_ session: SleepSession, context: ModelContext) {
        guard session.isFinished else { return }
        let owner = session.owner
        let start = weekStart(session.startDate)
        let descriptor = FetchDescriptor<WeeklySummary>(
            predicate: #Predicate { $0.owner == owner && $0.weekStart == start })

        let summary: WeeklySummary
        if let existing = try? context.fetch(descriptor).first {
            summary = existing
        } else {
            summary = WeeklySummary(owner: owner, weekStart: start)
            context.insert(summary)
        }

        let s = SleepAnalyzer.summarize(session)
        let n = Double(summary.nights)
        func average(_ old: Double, _ new: Double) -> Double { (old * n + new) / (n + 1) }

        summary.avgDuration = average(summary.avgDuration, s.duration)
        summary.avgSnoreSeconds = average(summary.avgSnoreSeconds, s.snoreSeconds)
        summary.avgCough = average(summary.avgCough, Double(s.coughCount))
        summary.avgBreathingChanges = average(summary.avgBreathingChanges, Double(s.breathingChanges))
        if s.breathingChanges >= 5 || s.coughCount >= 5 { summary.cautionNights += 1 }
        summary.nights += 1
    }
}
