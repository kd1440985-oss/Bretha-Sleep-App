//
//  Calibration.swift
//  MyApp
//
//  Created by MAY THU AUNG on 2026/10/11.
//

import Foundation
import SwiftData

// MARK: - はじめの3夜 =「あなたのふだんの眠り」（ずっと保存）

enum Calibration {
    static let nights = 3
    /// 基準にする夜の最低記録時間（短いテストは基準に入れない）
    static let minDuration: TimeInterval = 2 * 3600

    static func count(owner: String, context: ModelContext) -> Int {
        let descriptor = FetchDescriptor<SleepSession>(
            predicate: #Predicate { $0.owner == owner && $0.isCalibration == true })
        return (try? context.fetchCount(descriptor)) ?? 0
    }

    /// 計測が終わったときに呼ぶ：基準の夜として登録し、週のまとめに加える
    static func finishNight(_ session: SleepSession, owner: String, context: ModelContext) {
        if !session.isCalibration,
           session.duration >= minDuration,
           count(owner: owner, context: context) < nights {
            session.isCalibration = true
        }
        WeeklyStore.record(session, context: context)
        try? context.save()
    }
}

// MARK: - 正常 / 要注意 の判定

struct NightStatus {
    enum Level { case calibrating, normal, caution }

    let level: Level
    let title: String
    let lines: [String]

    static func evaluate(_ session: SleepSession, analysis a: NightAnalysis) -> NightStatus {
        let s = a.summary

        if session.isCalibration {
            return NightStatus(
                level: .calibrating,
                title: "基準づくり \(min(a.baselineNights + 1, Calibration.nights))/\(Calibration.nights)夜目",
                lines: ["この夜を、あなたの「ふだんの眠り」として記録しました。",
                        "\(Calibration.nights)夜そろうと、次の夜から正常・要注意を判定します。"])
        }

        guard let base = a.baseline else {
            return NightStatus(
                level: .calibrating,
                title: "基準づくり中（\(a.baselineNights)/\(Calibration.nights)夜）",
                lines: ["2時間以上の記録が\(Calibration.nights)夜たまると、正常・要注意を判定できるようになります。"])
        }

        var lines: [String] = []
        if s.breathingChanges >= 5 {
            lines.append("いびきの後に呼吸が止まったような音が\(s.breathingChanges)回ありました")
        }
        if s.coughCount >= max(5, base.coughCount * 2) {
            lines.append("咳が\(s.coughCount)回ありました（ふだんは\(base.coughCount)回くらい）")
        }
        let snoreMinutes = Int(s.snoreSeconds / 60)
        if base.snoreSeconds >= 300, s.snoreSeconds > base.snoreSeconds * 1.5 {
            let ratio = String(format: "%.1f", s.snoreSeconds / base.snoreSeconds)
            lines.append("いびきが\(snoreMinutes)分ありました（ふだんの約\(ratio)倍）")
        } else if base.snoreSeconds < 300, s.snoreSeconds >= 20 * 60 {
            lines.append("いびきが\(snoreMinutes)分ありました（ふだんはほとんどなし）")
        }

        if lines.isEmpty {
            return NightStatus(level: .normal, title: "ふだんどおりの眠りでした",
                               lines: ["いびき・咳・呼吸は、あなたのふだんの範囲内です。"])
        }
        return NightStatus(level: .caution, title: "いつもと違う点がありました", lines: lines)
    }
}
