import SwiftUI
import SwiftData

// MARK: - ようこそ（最初の画面）

struct WelcomeView: View {
    @Environment(AuthStore.self) private var auth

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [Theme.bg, Color(hex: 0x1B1440), Color(hex: 0x2C1F5E)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                StarsView()

                VStack(spacing: 0) {
                    Spacer(minLength: 40)
                    MoonView(size: 130)
                        .padding(.bottom, 36)
                    Text("Bretha")
                        .font(.system(size: 40, weight: .semibold, design: .rounded))
                    Text("AI いびき・呼吸モニター")
                        .font(.subheadline)
                        .foregroundStyle(Theme.accentLight)
                        .padding(.top, 6)
                    Text("眠りを知って、\n健康を守る。")
                        .font(.title3)
                        .multilineTextAlignment(.center)
                        .lineSpacing(6)
                        .padding(.top, 28)

                    Spacer()

                    VStack(spacing: 12) {
                        Button("ゲストで始める") { auth.continueAsGuest() }
                            .buttonStyle(PrimaryButtonStyle())
                        NavigationLink("アカウント作成") { RegisterView() }
                            .buttonStyle(OutlineButtonStyle())
                        NavigationLink("ログイン") { LoginView() }
                            .buttonStyle(SoftButtonStyle())
                    }

                    Text("ゲストの記録は、あとで引き継げます")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                        .padding(.top, 18)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 24)
            }
            .foregroundStyle(Theme.text)
        }
    }
}

// MARK: - ログイン

struct LoginView: View {
    @Environment(AuthStore.self) private var auth
    @State private var username = ""
    @State private var password = ""
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section {
                TextField("ユーザー名", text: $username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textContentType(.username)
                SecureField("パスワード", text: $password)
                    .textContentType(.password)
            }
            .listRowBackground(Theme.card)

            if let errorMessage {
                Section {
                    Text(errorMessage).foregroundStyle(Theme.stop)
                }
                .listRowBackground(Theme.card)
            }

            Section {
                Button("ログイン") {
                    do {
                        try auth.login(username: username, password: password)
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(username.isEmpty || password.isEmpty)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        .scrollContentBackground(.hidden)
        .background(NightBackground())
        .navigationTitle("ログイン")
    }
}

// MARK: - アカウント作成

struct RegisterView: View {
    @Environment(AuthStore.self) private var auth
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var username = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section {
                TextField("ユーザー名（3〜20文字）", text: $username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textContentType(.username)
            }
            .listRowBackground(Theme.card)

            Section {
                SecureField("パスワード（6文字以上）", text: $password)
                    .textContentType(.newPassword)
                SecureField("パスワード（確認）", text: $confirm)
                    .textContentType(.newPassword)
            } footer: {
                Text("パスワードは暗号化して、iPhoneのキーチェーンに保存します。")
            }
            .listRowBackground(Theme.card)

            if auth.isGuest {
                Section {
                    Label("ゲストの記録はこのアカウントに引き継がれます", systemImage: "arrow.right.circle")
                        .font(.footnote)
                }
                .listRowBackground(Theme.card)
            }

            if let errorMessage {
                Section {
                    Text(errorMessage).foregroundStyle(Theme.stop)
                }
                .listRowBackground(Theme.card)
            }

            Section {
                Button("登録してはじめる", action: register)
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(username.isEmpty || password.isEmpty || confirm.isEmpty)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        .scrollContentBackground(.hidden)
        .background(NightBackground())
        .navigationTitle("アカウント作成")
    }

    private func register() {
        let wasGuest = auth.isGuest
        do {
            try auth.register(username: username, password: password, confirm: confirm)
            if wasGuest, let newOwner = auth.ownerID {
                moveGuestData(to: newOwner)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// ゲストの記録を新しいアカウントに移す
    private func moveGuestData(to newOwner: String) {
        let guest = AuthStore.guestOwner
        let descriptor = FetchDescriptor<SleepSession>(predicate: #Predicate { $0.owner == guest })
        guard let sessions = try? context.fetch(descriptor) else { return }
        sessions.forEach { $0.owner = newOwner }
        try? context.save()
    }
}
