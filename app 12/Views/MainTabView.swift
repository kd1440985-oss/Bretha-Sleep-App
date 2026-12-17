import SwiftUI
import SwiftData

enum AppTab: Hashable {
    case home, history, insights, profile
}

// MARK: - タブ画面 ＋ 夜の流れ（チェック → 計測 → 分析 → レポート）

struct MainTabView: View {
    let owner: String

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase

    @State private var recorder = SleepRecorder()
    @State private var tab: AppTab = .home
    @State private var showCheckIn = false
    @State private var pendingSession: SleepSession?
    @State private var activeSession: SleepSession?

    var body: some View {
        Group {
            switch tab {
            case .home:
                HomeView(owner: owner,
                         onStart: { showCheckIn = true },
                         onProfile: { tab = .profile })
            case .history:
                HistoryView(owner: owner)
            case .insights:
                InsightsView(owner: owner)
            case .profile:
                ProfileView(owner: owner)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CustomTabBar(selected: $tab) { showCheckIn = true }
        }
        .sheet(isPresented: $showCheckIn, onDismiss: startPendingSession) {
            CheckInView { checkIn in
                let session = SleepSession(owner: owner, checkIn: checkIn)
                context.insert(session)
                pendingSession = session
                showCheckIn = false
            }
        }
        .fullScreenCover(item: $activeSession) { session in
            NightFlowView(
                recorder: recorder,
                session: session,
                onStop: { recorder.stop()
                    Calibration.finishNight(session, owner: owner, context: context)
                },
                onCancel: {
                    recorder.stop()
                    context.delete(session)
                    try? context.save()
                    activeSession = nil
                },
                onClose: {
                    activeSession = nil
                    tab = .home
                }
            )
        }
        .task { DataRetention.purge(context) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { DataRetention.purge(context) }
        }
    }

    /// チェックの画面が閉じてから計測画面を開く
    private func startPendingSession() {
        guard let session = pendingSession else { return }
        pendingSession = nil
        activeSession = session
        Task { await recorder.start(session: session, context: context) }
    }
}

// MARK: - 下のタブバー（真ん中に月のボタン）

struct CustomTabBar: View {
    @Binding var selected: AppTab
    var onMoon: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            item(.home, "ホーム", "house.fill")
            item(.history, "履歴", "calendar")

            Button(action: onMoon) {
                Image(systemName: "moon.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(.white)
                    .frame(width: 64, height: 64)
                    .background(Theme.accent, in: Circle())
                    .overlay(Circle().stroke(Theme.bg, lineWidth: 6))
                    .shadow(color: Theme.accent.opacity(0.6), radius: 12, y: 6)
            }
            .buttonStyle(.plain)
            .offset(y: -26)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("おやすみ前チェック")

            item(.insights, "分析", "chart.bar.fill")
            item(.profile, "プロフィール", "person.crop.circle")
        }
        .padding(.top, 8)
        .frame(height: 62, alignment: .top)
        .background(Theme.tabBar.ignoresSafeArea(edges: .bottom))
    }

    private func item(_ tab: AppTab, _ title: String, _ icon: String) -> some View {
        Button {
            selected = tab
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 20))
                Text(title).font(.system(size: 10))
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(selected == tab ? Theme.accentLight : Theme.faint)
        }
        .buttonStyle(.plain)
    }
}
