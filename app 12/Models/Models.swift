import Foundation
import SwiftData

// MARK: - 一晩の記録

@Model
final class SleepSession {
    var owner: String = "guest"          // guest / user:名前
    var startDate: Date = Date.now
    var endDate: Date?
    // おやすみ前チェック
    var condition: String = "normal"
    var meal: String = "none"
    var alcohol: String = "none"
    var caffeine: String = "none"
    var posture: String = "back"
    var note: String = ""
    var stopNote: String = "" 
    var isCalibration: Bool = false      // はじめの3夜（基準・ずっと保存）

    @Relationship(deleteRule: .cascade, inverse: \SoundEvent.session)
    var events: [SoundEvent] = []

    init(owner: String, checkIn: CheckIn, startDate: Date = .now) {
        self.owner = owner
        self.startDate = startDate
        self.condition = checkIn.condition.rawValue
        self.meal = checkIn.meal.rawValue
        self.alcohol = checkIn.alcohol.rawValue
        self.caffeine = checkIn.caffeine.rawValue
        self.posture = checkIn.posture.rawValue
        self.note = checkIn.note
    }
}

// MARK: - 検出した音（音声そのものは保存しない）

@Model
final class SoundEvent {
    var startDate: Date
    var duration: Double      // 秒
    var label: String         // SoundKind.rawValue
    var confidence: Double
    var session: SleepSession?

    init(startDate: Date, duration: Double, label: String, confidence: Double) {
        self.startDate = startDate
        self.duration = duration
        self.label = label
        self.confidence = confidence
    }
}

/// Apple の音声分類AIのラベル
enum SoundKind: String, CaseIterable, Identifiable {
    case snoring, cough, gasp, sneeze
    var id: String { rawValue }

    var title: String {
        switch self {
        case .snoring: "いびき"
        case .cough:   "咳"
        case .gasp:    "あえぎ呼吸"
        case .sneeze:  "くしゃみ"
        }
    }

    var emoji: String {
        switch self {
        case .snoring: "😪"
        case .cough:   "😷"
        case .gasp:    "😮‍💨"
        case .sneeze:  "🤧"
        }
    }
}

// MARK: - おやすみ前チェックの選択肢

protocol CheckInOption: CaseIterable, Identifiable, Hashable, RawRepresentable
where RawValue == String, AllCases == [Self] {
    var title: String { get }
}

extension CheckInOption {
    var id: String { rawValue }
}

enum DayCondition: String, CheckInOption {
    case normal, stress, tired
    var title: String {
        switch self {
        case .normal: "普通"
        case .stress: "ストレス"
        case .tired:  "とても疲れた"
        }
    }
}

enum MealOption: String, CheckInOption {
    case nothing = "none", light, heavy
    var title: String {
        switch self {
        case .nothing: "なし"
        case .light:   "軽め"
        case .heavy:   "重め"
        }
    }
}

enum AlcoholOption: String, CheckInOption {
    case nothing = "none", little, much
    var title: String {
        switch self {
        case .nothing: "なし"
        case .little:  "1〜2杯"
        case .much:    "3杯以上"
        }
    }
}

enum CaffeineOption: String, CheckInOption {
    case nothing = "none", one, more
    var title: String {
        switch self {
        case .nothing: "なし"
        case .one:     "1杯"
        case .more:    "2杯以上"
        }
    }
}

enum PostureOption: String, CheckInOption {
    case back, side, front
    var title: String {
        switch self {
        case .back:  "仰向け"
        case .side:  "横向き"
        case .front: "うつ伏せ"
        }
    }
}

struct CheckIn {
    var condition = DayCondition.normal
    var meal = MealOption.nothing
    var alcohol = AlcoholOption.nothing
    var caffeine = CaffeineOption.nothing
    var posture = PostureOption.back
    var note = ""
}

// MARK: - 便利なプロパティ

extension SleepSession {
    var conditionItem: DayCondition { DayCondition(rawValue: condition) ?? .normal }
    var mealItem: MealOption { MealOption(rawValue: meal) ?? .nothing }
    var alcoholItem: AlcoholOption { AlcoholOption(rawValue: alcohol) ?? .nothing }
    var caffeineItem: CaffeineOption { CaffeineOption(rawValue: caffeine) ?? .nothing }
    var postureItem: PostureOption { PostureOption(rawValue: posture) ?? .back }

    var isFinished: Bool { endDate != nil }

    /// ベースラインに使う「ふだんの夜」（お酒なし・普通の調子・重い食事なし）
    var isNormalNight: Bool {
        alcoholItem == .nothing && conditionItem == .normal && mealItem != .heavy
    }

    var duration: TimeInterval {
        (endDate ?? .now).timeIntervalSince(startDate)
    }

    /// レポートに表示する「昨夜のメモ」
    var checkInTags: [String] {
        var tags: [String] = []
        if conditionItem != .normal { tags.append(conditionItem.title) }
        if mealItem != .nothing { tags.append("食事 \(mealItem.title)") }
        if alcoholItem != .nothing { tags.append("お酒 \(alcoholItem.title)") }
        if caffeineItem != .nothing { tags.append("カフェイン \(caffeineItem.title)") }
        tags.append(postureItem.title)
        return tags
    }

    static func hm(_ t: TimeInterval) -> String {
        let m = max(0, Int(t) / 60)
        return "\(m / 60)h \(m % 60)m"
    }
}

// MARK: - 設定値

enum AppSettings {
    static let retentionKey = "retentionDays"
    static let bedtimeKey = "bedtimeGoalMinutes"
    static let sleepGoalKey = "sleepGoalHours"

    /// 記録の保存期間（7日 / 30日）
    static var retentionDays: Int { DataRetention.nightDays }

    /// 目標の就寝時刻（0時からの分）初期値 23:00
    static var bedtimeMinutes: Int {
        UserDefaults.standard.object(forKey: bedtimeKey) as? Int ?? 23 * 60
    }

    /// 目標の睡眠時間 初期値 7.5時間
    static var sleepGoalHours: Double {
        let v = UserDefaults.standard.double(forKey: sleepGoalKey)
        return v == 0 ? 7.5 : v
    }
}

// MARK: - 古い記録の自動削除

enum DataRetention {
    static let nightDays = 7      // 毎晩の記録：1週間で削除（はじめの3夜は除く）
    static let weeklyDays = 30    // 週ごとのまとめ：1か月で削除

    static func purge(_ context: ModelContext) {
        if let cutoff = Calendar.current.date(byAdding: .day, value: -nightDays, to: .now) {
            let nights = FetchDescriptor<SleepSession>(
                predicate: #Predicate { $0.startDate < cutoff && $0.isCalibration == false })
            (try? context.fetch(nights))?.forEach { context.delete($0) }
        }
        if let cutoff = Calendar.current.date(byAdding: .day, value: -weeklyDays, to: .now) {
            let weeks = FetchDescriptor<WeeklySummary>(predicate: #Predicate { $0.weekStart < cutoff })
            (try? context.fetch(weeks))?.forEach { context.delete($0) }
        }
        try? context.save()
    }
}
