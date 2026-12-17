import SwiftUI
import SwiftData

// MARK: - プロフィール

struct ProfileView: View {
    let owner: String

    @Environment(AuthStore.self) private var auth
    @Environment(\.modelContext) private var context
    @Query private var sessions: [SleepSession]

    @AppStorage(AppSettings.retentionKey) private var retentionDays = 30
    @AppStorage(AppSettings.bedtimeKey) private var bedtimeMinutes = 23 * 60
    @AppStorage(AppSettings.sleepGoalKey) private var sleepGoalHours = 7.5

    @State private var showRegister = false
    @State private var confirmDeleteData = false
    @State private var confirmDeleteAccount = false

    init(owner: String) {
        self.owner = owner
        _sessions = Query(filter: #Predicate<SleepSession> { $0.owner == owner })
    }

    private var finished: [SleepSession] { sessions.filter(\.isFinished) }

    private var averageSnoreMinutes: Int {
        guard !finished.isEmpty else { return 0 }
        let total = finished.map { SleepAnalyzer.summarize($0).snoreSeconds }.reduce(0, +)
        return Int(total / Double(finished.count) / 60)
    }

    private var averageSleep: String {
        guard !finished.isEmpty else { return "—" }
        return SleepSession.hm(finished.map(\.duration).reduce(0, +) / Double(finished.count))
    }

    private var bedtime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: bedtimeMinutes / 60, minute: bedtimeMinutes % 60,
                                      second: 0, of: .now) ?? .now
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                bedtimeMinutes = (c.hour ?? 23) * 60 + (c.minute ?? 0)
            }
        )
    }

    var body: some View {
        NavigationStack {
            List {
                // プロフィール
                Section {
                    HStack(spacing: 14) {
                        Text(String(auth.displayName.prefix(1)).uppercased())
                            .font(.title2.bold())
                            .frame(width: 60, height: 60)
                            .background(Theme.accent, in: Circle())
                        VStack(alignment: .leading, spacing: 4) {
                            Text(auth.displayName).font(.title3.bold())
                            Text(auth.isGuest ? "ゲストで利用中" : "アカウント")
                                .font(.caption)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                    .padding(.vertical, 6)

                    HStack {
                        stat("記録した夜", "\(finished.count)夜")
                        stat("平均いびき", "\(averageSnoreMinutes)分")
                        stat("平均睡眠", averageSleep)
                    }
                }
                .listRowBackground(Theme.card)

                // 睡眠の目標（アドバイスに使われる）
                Section {
                    DatePicker("目標の就寝時刻", selection: bedtime, displayedComponents: .hourAndMinute)
                    Stepper("目標の睡眠時間  \(sleepGoalHours, specifier: "%.1f")時間",
                            value: $sleepGoalHours, in: 5...10, step: 0.5)
                } header: {
                    Text("睡眠の目標")
                } footer: {
                    Text("朝のレポートのアドバイス（早く寝ましょう など）に使われます。")
                }
                .listRowBackground(Theme.card)

                // データとプライバシー
                Section("データとプライバシー") {
                    Picker("記録の保存期間", selection: $retentionDays) {
                        Text("7日").tag(7)
                        Text("30日").tag(30)
                    }
                    Label("音声そのものは保存しません", systemImage: "waveform.slash")
                    Label("分析はiPhoneの中だけで行います", systemImage: "lock.iphone")
                    Button("この記録をすべて削除", role: .destructive) { confirmDeleteData = true }
                }
                .listRowBackground(Theme.card)

                // アカウント
                Section("アカウント") {
                    if auth.isGuest {
                        Button("アカウントを作成（記録を引き継ぐ）") { showRegister = true }
                        Button("ゲストを終了") { auth.logout() }
                    } else {
                        Button("ログアウト") { auth.logout() }
                        Button("アカウントを削除", role: .destructive) { confirmDeleteAccount = true }
                    }
                }
                .listRowBackground(Theme.card)

                Section {
                    Text("このアプリは医療機器ではなく、病気の診断はできません。気になる症状が続く場合は医療機関に相談してください。")
                        .font(.caption)
                        .foregroundStyle(Theme.faint)
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .background(NightBackground())
            .navigationTitle("プロフィール")
            .onChange(of: retentionDays) { _, _ in DataRetention.purge(context) }
            .sheet(isPresented: $showRegister) {
                NavigationStack { RegisterView() }
            }
            .confirmationDialog("記録をすべて削除しますか？", isPresented: $confirmDeleteData, titleVisibility: .visible) {
                Button("削除する", role: .destructive, action: deleteAllData)
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("この操作は取り消せません。")
            }
            .confirmationDialog("アカウントを削除しますか？", isPresented: $confirmDeleteAccount, titleVisibility: .visible) {
                Button("アカウントと記録を削除", role: .destructive) {
                    deleteAllData()
                    auth.deleteAccount()
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("アカウント情報とすべての記録が削除されます。")
            }
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 18, weight: .semibold, design: .rounded))
            Text(title).font(.caption2).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private func deleteAllData() {
        sessions.forEach { context.delete($0) }
        try? context.save()
    }
}
