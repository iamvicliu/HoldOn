import AppKit
import SwiftUI

/// HoldOn 极简工程美学设计 Token（纯白画布 + 浅灰表面 + 1px 极细线框 + 黑白主次操作 + 莫兰迪状态徽章）
enum HoldOnTheme {
    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? dark : light
            let r = CGFloat((hex >> 16) & 0xFF) / 255.0
            let g = CGFloat((hex >> 8) & 0xFF) / 255.0
            let b = CGFloat(hex & 0xFF) / 255.0
            return NSColor(calibratedRed: r, green: g, blue: b, alpha: 1.0)
        })
    }

    // MARK: - Surface
    static let bgPage = dynamic(light: 0xFFFFFF, dark: 0x111113)
    static let bgHeader = dynamic(light: 0xFAFAFA, dark: 0x18181B)
    static let bgTrack = dynamic(light: 0xF0F0F0, dark: 0x242428)
    static let bgSecondary = dynamic(light: 0xEEEEEE, dark: 0x27272B)
    static let bgSecondaryHover = dynamic(light: 0xDDDDDD, dark: 0x323238)
    static let bgRowHover = dynamic(light: 0xFAFAFA, dark: 0x1A1A1E)

    // MARK: - Borders (1px)
    static let borderCard = dynamic(light: 0xE5E5E5, dark: 0x2C2C32)
    static let borderSubtle = dynamic(light: 0xEEEEEE, dark: 0x232328)
    static let borderDropActive = dynamic(light: 0x080808, dark: 0xE4E4E7)

    // MARK: - Ink
    static let inkPrimary = dynamic(light: 0x080808, dark: 0xF4F4F5)
    static let inkBlack = dynamic(light: 0x000000, dark: 0xFFFFFF)
    static let inkInverse = dynamic(light: 0xFFFFFF, dark: 0x09090B)
    static let inkSecondary = dynamic(light: 0x767676, dark: 0xA1A1AA)
    static let inkMuted = dynamic(light: 0x999999, dark: 0x71717A)
    static let inkIdle = dynamic(light: 0xBBBBBB, dark: 0x52525B)

    // MARK: - Low-saturation Morandi Status Badges
    static let stateGreenFg = dynamic(light: 0x00875B, dark: 0x34D399)
    static let stateGreenBg = dynamic(light: 0xE6F6EE, dark: 0x0F2B21)

    static let stateLatestFg = dynamic(light: 0x3D6E6A, dark: 0x5EEAD4)
    static let stateLatestBg = dynamic(light: 0xE8F4F2, dark: 0x132B29)

    static let stateWarnFg = dynamic(light: 0xA8651A, dark: 0xFBBF24)
    static let stateWarnBg = dynamic(light: 0xFDF3E7, dark: 0x2E2212)

    static let stateRedFg = dynamic(light: 0xC23B3B, dark: 0xF87171)
    static let stateRedBg = dynamic(light: 0xFDECEC, dark: 0x301618)

    // MARK: - Radii (Continuous Superellipse)
    static let radiusCard: CGFloat = 12
    static let radiusStrip: CGFloat = 10
    static let radiusBtn: CGFloat = 6
    static let radiusBadge: CGFloat = 6
}

// MARK: - Tactile Minimalist Button Styles (Zero @State, Pure SwiftUI)

struct HoldOnPrimaryButtonStyle: ButtonStyle {
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 12 : 12.5, weight: .medium))
            .foregroundStyle(HoldOnTheme.inkInverse)
            .padding(.horizontal, compact ? 10 : 12)
            .frame(height: compact ? 26 : 30)
            .background(
                RoundedRectangle(cornerRadius: HoldOnTheme.radiusBtn, style: .continuous)
                    .fill(HoldOnTheme.inkBlack.opacity(configuration.isPressed ? 0.82 : 1.0))
            )
            .scaleEffect(configuration.isPressed ? 0.972 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct HoldOnSecondaryButtonStyle: ButtonStyle {
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 11.5 : 12, weight: .medium))
            .foregroundStyle(HoldOnTheme.inkPrimary)
            .padding(.horizontal, compact ? 9 : 11)
            .frame(height: compact ? 24 : 28)
            .background(
                RoundedRectangle(cornerRadius: HoldOnTheme.radiusBtn, style: .continuous)
                    .fill(configuration.isPressed ? HoldOnTheme.bgSecondaryHover : HoldOnTheme.bgSecondary)
            )
            .scaleEffect(configuration.isPressed ? 0.972 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct HoldOnGhostButtonStyle: ButtonStyle {
    var destructive: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .regular))
            .foregroundStyle(destructive ? HoldOnTheme.stateRedFg : HoldOnTheme.inkSecondary)
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background(
                RoundedRectangle(cornerRadius: HoldOnTheme.radiusBtn, style: .continuous)
                    .fill(configuration.isPressed ? HoldOnTheme.bgTrack : Color.clear)
            )
            .scaleEffect(configuration.isPressed ? 0.972 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct HoldOnPillActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(HoldOnTheme.inkSecondary)
            .padding(.horizontal, 9)
            .frame(height: 20)
            .background(
                Capsule(style: .continuous)
                    .fill(HoldOnTheme.bgPage.opacity(configuration.isPressed ? 0.7 : 1.0))
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct HoldOnBadge: View {
    let text: String
    let fg: Color
    let bg: Color

    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(fg)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: HoldOnTheme.radiusBadge, style: .continuous)
                    .fill(bg)
            )
            .lineLimit(1)
    }
}
