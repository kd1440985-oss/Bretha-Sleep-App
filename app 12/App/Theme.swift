import SwiftUI

// MARK: - アプリ全体の色

enum Theme {
    static let bg          = Color(hex: 0x0E0B1F)
    static let card        = Color(hex: 0x1A1533)
    static let card2       = Color(hex: 0x241D45)
    static let border      = Color(hex: 0x2A2350)
    static let accent      = Color(hex: 0x6D4CF5)
    static let accentLight = Color(hex: 0xC4B5FD)
    static let text        = Color(hex: 0xF2EFFF)
    static let muted       = Color(hex: 0xB8B1D9)
    static let faint       = Color(hex: 0x8F89AD)
    static let snore       = Color(hex: 0x8B6CFF)
    static let breath      = Color(hex: 0xF472B6)
    static let cough       = Color(hex: 0xFB923C)
    static let stop        = Color(hex: 0xE8466F)
    static let good        = Color(hex: 0x86EFAC)
    static let warn        = Color(hex: 0xFDBA74)
    static let moon        = Color(hex: 0xF4D58D)
    static let tabBar      = Color(hex: 0x15112B)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

// MARK: - 背景

struct NightBackground: View {
    var body: some View {
        ZStack {
            Theme.bg
            RadialGradient(colors: [Color(hex: 0x2A1F5C), .clear],
                           center: .topTrailing, startRadius: 0, endRadius: 520)
        }
        .ignoresSafeArea()
    }
}

struct StarsView: View {
    private let stars: [(x: CGFloat, y: CGFloat, alpha: Double)] = [
        (0.10, 0.10, 0.8), (0.82, 0.08, 0.6), (0.77, 0.25, 0.9), (0.18, 0.30, 0.5),
        (0.50, 0.05, 0.7), (0.90, 0.40, 0.4), (0.30, 0.18, 0.6), (0.62, 0.33, 0.5)
    ]

    var body: some View {
        GeometryReader { geo in
            ForEach(stars.indices, id: \.self) { i in
                Circle()
                    .fill(.white)
                    .frame(width: 3, height: 3)
                    .opacity(stars[i].alpha)
                    .position(x: geo.size.width * stars[i].x, y: geo.size.height * stars[i].y)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// 三日月
struct MoonView: View {
    var size: CGFloat = 130

    var body: some View {
        Circle()
            .fill(Theme.moon)
            .frame(width: size, height: size)
            .mask {
                ZStack {
                    Circle()
                    Circle()
                        .offset(x: size * 0.32, y: -size * 0.22)
                        .blendMode(.destinationOut)
                }
                .compositingGroup()
            }
            .shadow(color: Theme.moon.opacity(0.5), radius: 24)
            .accessibilityHidden(true)
    }
}

// MARK: - カード・ボタン

struct CardModifier: ViewModifier {
    var highlight = false

    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20)
                .stroke(highlight ? Color(hex: 0x4A3A9E) : Theme.border))
    }
}

extension View {
    func card(highlight: Bool = false) -> some View {
        modifier(CardModifier(highlight: highlight))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(color, in: RoundedRectangle(cornerRadius: 16))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.medium))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: 0x7C5CFF), lineWidth: 1.5))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct SoftButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.medium))
            .foregroundStyle(Color(hex: 0xE4DEFF))
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// 選択ボタン（おやすみ前チェック）
struct ChipButton: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(selected ? .bold : .regular))
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(selected ? .white : Theme.text.opacity(0.85))
                .background(selected ? Color(hex: 0x3B2C8A) : Theme.card,
                            in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12)
                    .stroke(selected ? Color(hex: 0x8B6CFF) : Color(hex: 0x3A3166)))
        }
        .buttonStyle(.plain)
    }
}

/// 小さな数字カード
struct StatTile: View {
    let title: String
    let value: String
    let unit: String
    var color: Color = .white
    var caption: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Theme.muted)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value).font(.system(size: 24, weight: .semibold, design: .rounded))
                Text(unit).font(.caption)
            }
            .foregroundStyle(color)
            if let caption {
                Text(caption).font(.caption2).foregroundStyle(Theme.faint)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.border))
    }
}
