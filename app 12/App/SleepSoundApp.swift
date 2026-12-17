import SwiftUI
import SwiftData

@main
struct SleepSoundApp: App {
    @State private var auth = AuthStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(auth)
                .preferredColorScheme(.dark)
                .tint(Theme.accentLight)
        }
        // データはすべてこのiPhoneの中だけに保存
        .modelContainer(for: [SleepSession.self, SoundEvent.self, WeeklySummary.self])
    }
}

/// ログインしていなければ ようこそ画面、していればタブ画面
struct RootView: View {
    @Environment(AuthStore.self) private var auth

    var body: some View {
        Group {
            if let owner = auth.ownerID {
                MainTabView(owner: owner)
                    .id(owner)
            } else {
                WelcomeView()
            }
        }
        .animation(.default, value: auth.ownerID)
    }
}
