import Foundation
import Observation
import CryptoKit
import Security

// MARK: - Account စနစ် (iPhone ထဲမှာပဲ သိမ်း၊ server မသုံး)
// Password ကို ဒီအတိုင်း မသိမ်းဘဲ salt + SHA256 hash ပြောင်းပြီး Keychain ထဲမှာ သိမ်းတယ်

enum AuthMode: Equatable {
    case signedOut
    case guest
    case user(String)
}

enum AuthError: LocalizedError {
    case usernameTooShort
    case passwordTooShort
    case passwordMismatch
    case usernameTaken
    case wrongCredentials
    case keychainFailed

    var errorDescription: String? {
        switch self {
        case .usernameTooShort: "ユーザー名は3〜20文字で入力してください。"
        case .passwordTooShort: "パスワードは6文字以上にしてください。"
        case .passwordMismatch: "パスワードが一致しません。"
        case .usernameTaken:    "このユーザー名はすでに使われています。"
        case .wrongCredentials: "ユーザー名またはパスワードが違います。"
        case .keychainFailed:   "アカウントを保存できませんでした。"
        }
    }
}

@MainActor
@Observable
final class AuthStore {
    private(set) var mode: AuthMode = .signedOut

    static let guestOwner = "guest"
    private static let sessionKey = "currentUser"

    init() {
        // 前回ログインしていたら自動でログイン状態に戻す
        guard let saved = UserDefaults.standard.string(forKey: Self.sessionKey) else { return }
        if saved == Self.guestOwner {
            mode = .guest
        } else if Keychain.read(account: saved) != nil {
            mode = .user(saved)
        }
    }

    /// 記録データの持ち主 ID（ログアウト中は nil）
    var ownerID: String? {
        switch mode {
        case .signedOut:       nil
        case .guest:           Self.guestOwner
        case .user(let name):  "user:\(name)"
        }
    }

    var displayName: String {
        switch mode {
        case .signedOut:       ""
        case .guest:           "ゲスト"
        case .user(let name):  name
        }
    }

    var isGuest: Bool { mode == .guest }

    // MARK: 操作

    func register(username: String, password: String, confirm: String) throws {
        let name = Self.normalize(username)
        guard (3...20).contains(name.count) else { throw AuthError.usernameTooShort }
        guard password.count >= 6 else { throw AuthError.passwordTooShort }
        guard password == confirm else { throw AuthError.passwordMismatch }
        guard Keychain.read(account: name) == nil else { throw AuthError.usernameTaken }

        let salt = Self.randomSalt()
        let credential = Credential(salt: salt, hash: Self.hash(password, salt: salt))
        guard let data = try? JSONEncoder().encode(credential),
              Keychain.save(data, account: name) else { throw AuthError.keychainFailed }
        signIn(.user(name), key: name)
    }

    func login(username: String, password: String) throws {
        let name = Self.normalize(username)
        guard let data = Keychain.read(account: name),
              let credential = try? JSONDecoder().decode(Credential.self, from: data),
              credential.hash == Self.hash(password, salt: credential.salt)
        else { throw AuthError.wrongCredentials }
        signIn(.user(name), key: name)
    }

    func continueAsGuest() {
        signIn(.guest, key: Self.guestOwner)
    }

    func logout() {
        mode = .signedOut
        UserDefaults.standard.removeObject(forKey: Self.sessionKey)
    }

    /// アカウント情報を Keychain から削除（記録データは呼び出し側で削除）
    func deleteAccount() {
        if case .user(let name) = mode {
            Keychain.delete(account: name)
        }
        logout()
    }

    // MARK: 内部処理

    private func signIn(_ newMode: AuthMode, key: String) {
        mode = newMode
        UserDefaults.standard.set(key, forKey: Self.sessionKey)
    }

    private struct Credential: Codable {
        let salt: Data
        let hash: Data
    }

    private static func normalize(_ username: String) -> String {
        username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func randomSalt() -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes)
    }

    private static func hash(_ password: String, salt: Data) -> Data {
        Data(SHA256.hash(data: salt + Data(password.utf8)))
    }
}

// MARK: - Keychain (iPhone の安全な保存場所)

enum Keychain {
    private static let service = "SleepSound.accounts"

    static func save(_ data: Data, account: String) -> Bool {
        delete(account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    static func read(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
