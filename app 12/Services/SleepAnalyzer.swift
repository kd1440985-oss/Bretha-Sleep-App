import Foundation
import SwiftData

// MARK: - 分析結果の型

struct NightSummary {
    var duration: TimeInterval = 0
    var snoreSeconds: TimeInterval = 0
    var snoreCount = 0
    var coughCount = 0
    var breathingChanges = 0      // いびき → 10秒以上の無音 → あえぎ呼吸
}

struct Advice: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let message: String
    var important = false
}

struct NightAnalysis {
    let summary: NightSummary
    let baseline: NightSummary?
    let baselineNights: Int
    let snoreChange: Double?      // +0.32 = いつもより32%多い
    let headline: String
    let advice: [Advice]
}

// MARK: - 分析（iPhoneの中だけで計算）

enum SleepAnalyzer {
    static let baselineTarget = 7
    static let minNightsForBaseline = 3

    /// 一晩の音を集計
    static func summarize(_ session: SleepSession) -> NightSummary {
        var s = NightSummary()
        s.duration = session.duration
        var lastSnoreEnd: Date?

        for e in session.events.sorted(by: { $0.startDate < $1.startDate }) {
            switch SoundKind(rawValue: e.label) {
            case .snoring:
                s.snoreSeconds += max(e.duration, 1)
                s.snoreCount += 1
                lastSnoreEnd = e.startDate.addingTimeInterval(e.duration)
            case .cough:
                s.coughCount += 1
                lastSnoreEnd = nil
            case .gasp:
                if let end = lastSnoreEnd {
                    let silence = e.startDate.timeIntervalSince(end)
                    if silence >= 10 && silence <= 90 { s.breathingChanges += 1 }
                }
                lastSnoreEnd = nil
            default:
                break
            }
        }
        return s
    }

    /// あなたの「いつもの眠り」（ふだんの夜・最大14夜の平均）
    static func baseline(for session: SleepSession, in history: [SleepSession]) -> (NightSummary?, Int) {
        let nights = history
            .filter {
                $0.persistentModelID != session.persistentModelID
                && $0.isFinished && $0.isNormalNight
                && $0.startDate < session.startDate
            }
            .sorted { $0.startDate > $1.startDate }
            .prefix(14)

        guard nights.count >= minNightsForBaseline else { return (nil, nights.count) }

        let sums = nights.map(summarize)
        let n = Double(sums.count)
        var b = NightSummary()
        b.duration = sums.map(\.duration).reduce(0, +) / n
        b.snoreSeconds = sums.map(\.snoreSeconds).reduce(0, +) / n
        b.snoreCount = Int((Double(sums.map(\.snoreCount).reduce(0, +)) / n).rounded())
        b.coughCount = Int((Double(sums.map(\.coughCount).reduce(0, +)) / n).rounded())
        b.breathingChanges = Int((Double(sums.map(\.breathingChanges).reduce(0, +)) / n).rounded())
        return (b, nights.count)
    }

    static func analyze(_ session: SleepSession, history: [SleepSession]) -> NightAnalysis {
        let s = summarize(session)
        let (base, count) = baseline(for: session, in: history)

        var change: Double?
        if let base, base.snoreSeconds >= 60 {
            change = (s.snoreSeconds - base.snoreSeconds) / base.snoreSeconds
        }

        return NightAnalysis(
            summary: s,
            baseline: base,
            baselineNights: count,
            snoreChange: change,
            headline: headline(s, base: base, change: change, count: count),
            advice: advice(for: session, s, base: base, change: change)
        )
    }

    // MARK: ひとこと

    private static func headline(_ s: NightSummary, base: NightSummary?, change: Double?, count: Int) -> String {
        if s.duration < 30 * 60 {
            return "記録時間が短いため、くわしい分析はできませんでした"
        }
        if base == nil {
            return "あなたの基準を作成中です（\(count)/\(baselineTarget)夜）"
        }
        guard let change else {
            return s.snoreSeconds < 60 ? "いびきはほとんどありませんでした" : "いびきが少しありました"
        }
        if change > 0.2 { return "いびきがいつもより多めでした" }
        if change < -0.2 { return "いびきがいつもより少なめでした" }
        return "いつもと同じくらいの眠りでした"
    }

    // MARK: 健康アドバイス（ルールに基づいて作成）

    private static func advice(for session: SleepSession, _ s: NightSummary,
                               base: NightSummary?, change: Double?) -> [Advice] {
        var list: [Advice] = []

        // 呼吸の変化
        if s.breathingChanges >= 5 {
            list.append(Advice(
                icon: "lungs.fill",
                title: "呼吸の変化が多めでした",
                message: "いびきの後に呼吸が止まったような音が\(s.breathingChanges)回ありました。このような夜が続く場合は、睡眠外来などの医療機関に相談してみてください。",
                important: true))
        }

        // 就寝時刻
        let goal = AppSettings.bedtimeMinutes
        let lateMinutes = minutesFromEvening(session.startDate) - (goal - 18 * 60 + 1440) % 1440
        if lateMinutes >= 60 {
            list.append(Advice(
                icon: "moon.zzz.fill",
                title: "寝る時間が遅めでした",
                message: "目標（\(timeText(goal))）より\(lateMinutes / 60)時間\(lateMinutes % 60)分遅く寝ています。今夜は30分早く布団に入ってみましょう。"))
        }

        // 睡眠時間
        let goalHours = AppSettings.sleepGoalHours
        if s.duration >= 30 * 60 && s.duration < (goalHours - 1) * 3600 {
            list.append(Advice(
                icon: "bed.double.fill",
                title: "睡眠時間が短めです",
                message: "記録時間は\(SleepSession.hm(s.duration))でした。目標の\(String(format: "%.1f", goalHours))時間に近づけるため、早めに寝る準備を始めましょう。"))
        }

        let moreSnoring = (change ?? 0) > 0.2

        if moreSnoring && session.alcoholItem != .nothing {
            list.append(Advice(
                icon: "wineglass.fill",
                title: "お酒といびき",
                message: "お酒を飲んだ夜はいびきが増えやすくなります。飲むなら寝る3時間前までにしましょう。"))
        }

        if moreSnoring && session.postureItem == .back {
            list.append(Advice(
                icon: "figure.mind.and.body",
                title: "横向きで寝てみましょう",
                message: "仰向けは舌が喉に落ちやすく、いびきが出やすい姿勢です。抱き枕を使うと横向きを保ちやすくなります。"))
        }

        if session.mealItem == .heavy {
            list.append(Advice(
                icon: "fork.knife",
                title: "寝る前の食事",
                message: "夕食は寝る3時間前までに済ませると、眠りが深くなりやすいです。"))
        }

        if session.caffeineItem == .more {
            list.append(Advice(
                icon: "cup.and.saucer.fill",
                title: "カフェイン",
                message: "カフェインの効果は5〜6時間続きます。午後2時以降は控えめにしましょう。"))
        }

        if session.conditionItem != .normal {
            list.append(Advice(
                icon: "heart.fill",
                title: "ストレス・疲れ",
                message: "寝る前の30分はスマホを置いて、ぬるめのお風呂や深呼吸でリラックスしましょう。"))
        }

        let coughHigh = s.coughCount >= 5 || (base.map { s.coughCount >= max(3, $0.coughCount * 2) } ?? false)
        if coughHigh {
            list.append(Advice(
                icon: "humidity.fill",
                title: "咳が多めでした",
                message: "部屋の乾燥に気をつけて、加湿してみましょう。咳が2週間以上続く場合は医療機関へ。"))
        }

        if list.isEmpty {
            list.append(Advice(
                icon: "sparkles",
                title: "よく眠れたようです",
                message: "この調子で、毎日同じ時間に寝る習慣を続けましょう。"))
        }
        return list
    }

    // MARK: 生活習慣との関係（分析タブ）

    /// 条件に当てはまる夜は、そうでない夜と比べていびきが何%多いか
    static func snoreDifference(_ sessions: [SleepSession], where matches: (SleepSession) -> Bool) -> Double? {
        let finished = sessions.filter(\.isFinished)
        let a = finished.filter(matches).map { summarize($0).snoreSeconds }
        let b = finished.filter { !matches($0) }.map { summarize($0).snoreSeconds }
        guard a.count >= 2, b.count >= 2 else { return nil }
        let meanA = a.reduce(0, +) / Double(a.count)
        let meanB = b.reduce(0, +) / Double(b.count)
        guard meanB >= 60 else { return nil }
        return (meanA - meanB) / meanB
    }

    // MARK: 時刻の計算

    /// 18:00 からの経過分（夜をまたいでも比べやすくする）
    static func minutesFromEvening(_ date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return (m - 18 * 60 + 1440) % 1440
    }

    static func timeText(_ minutes: Int) -> String {
        String(format: "%d:%02d", minutes / 60, minutes % 60)
    }
}
