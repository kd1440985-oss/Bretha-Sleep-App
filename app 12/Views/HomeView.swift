import SwiftUI
import SwiftData

struct HomeView: View {
    var onStart: () -> Void
    var onProfile: () -> Void

    @Environment(AuthStore.self) private var auth
    @Query private var sessions: [SleepSession]

    init(owner: String, onStart: @escaping () -> Void, onProfile: @escaping () -> Void) {
        self.onStart = onStart
        self.onProfile = onProfile
        _sessions = Query(filter: #Predicate<SleepSession> { $0.owner == owner },
                          sort: \SleepSession.startDate, order: .reverse)
    }

    private var finished: [SleepSession] { sessions.filter(\.isFinished) }
    private var normalNights: Int { min(finished.filter(\.isNormalNight).count, SleepAnalyzer.baselineTarget) }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<11:  "おはようございます、"
        case 11..<17: "こんにちは、"
        default:      "こんばんは、"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    tonightCard
                    if let last = finished.first {
                        NavigationLink {
                            ReportView(session: last)
                        } label: {
                            LastNightCard(session: last, history: finished)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text("今夜から記録をはじめましょう")
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                            .card()
                    }
                    baselineCard
                }
                .padding(20)
            }
            .background(NightBackground())
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(greeting).font(.subheadline).foregroundStyle(Theme.muted)
                Text("\(auth.displayName)さん").font(.title2.bold())
            }
            Spacer()
            Button(action: onProfile) {
                Image(systemName: "person.fill")
                    .foregroundStyle(Theme.accentLight)
                    .frame(width: 44, height: 44)
                    .background(Theme.card, in: Circle())
                    .overlay(Circle().stroke(Theme.border))
            }
            .accessibilityLabel("プロフィール")
        }
        .padding(.top, 8)
    }

    private var tonightCard: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("今夜の計測").font(.footnote).foregroundStyle(Theme.accentLight)
                Text("おやすみの準備").font(.title3.bold())
                Text("いびき・咳を朝まで記録")
                    .font(.caption)
                    .foregroundStyle(Theme.text.opacity(0.85))
            }
            Spacer()
            Button(action: onStart) {
                Image(systemName: "play.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(.white)
                    .frame(width: 72, height: 72)
                    .background(Theme.accent, in: Circle())
                    .overlay(Circle().stroke(Theme.accent.opacity(0.3), lineWidth: 8).padding(-4))
            }
            .accessibilityLabel("計測をはじめる")
        }
        .padding(22)
        .background(
            LinearGradient(colors: [Color(hex: 0x3A2A86), Color(hex: 0x1E1748)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color(hex: 0x4A3A9E)))
    }

    private var baselineCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("あなたの基準づくり").font(.headline)
                Spacer()
                Text("\(normalNights) / \(SleepAnalyzer.baselineTarget) 夜")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.accentLight)
            }
            ProgressView(value: Double(normalNights), total: Double(SleepAnalyzer.baselineTarget))
                .tint(Color(hex: 0x7C5CFF))
            Text(normalNights >= SleepAnalyzer.baselineTarget
                 ? "基準ができました"
                 : "ふだんの夜（お酒なし・普通の調子）が\(SleepAnalyzer.baselineTarget)夜たまると、あなた専用の「いつもの眠り」ができます。")
                .font(.caption)
                .foregroundStyle(Theme.muted)
        }
        .card()
    }
}

// MARK: - 昨夜のまとめ

struct LastNightCard: View {
    let session: SleepSession
    let history: [SleepSession]

    var body: some View {
        let a = SleepAnalyzer.analyze(session, history: history)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("前回のまとめ").font(.headline)
                Spacer()
                Text(session.startDate.formatted(.dateTime.month().day().weekday()) + " ›")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
            HStack {
                summaryItem("記録時間", SleepSession.hm(a.summary.duration), .white)
                summaryItem("いびき", "\(Int(a.summary.snoreSeconds / 60))分", Theme.accentLight)
                summaryItem("咳", "\(a.summary.coughCount)回", Theme.warn)
            }
            Text(a.headline)
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))
        }
        .card()
    }

    private func summaryItem(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Theme.muted)
            Text(value).font(.system(size: 20, weight: .semibold, design: .rounded)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
