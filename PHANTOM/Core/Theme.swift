//
//  Theme.swift
//  Hệ thống thiết kế của PHANTOM: nền tối, số dùng font mono, viền mảnh.
//

import SwiftUI

enum PT {
    // Nền
    static let bg = Color(red: 0.027, green: 0.031, blue: 0.043)          // #07080B
    static let surface = Color(red: 0.063, green: 0.075, blue: 0.094)     // #101318
    static let surfaceHi = Color(red: 0.086, green: 0.102, blue: 0.125)   // #161A20
    static let stroke = Color.white.opacity(0.065)

    // Chữ
    static let text = Color(red: 0.910, green: 0.929, blue: 0.961)
    static let dim = Color(red: 0.545, green: 0.588, blue: 0.647)
    static let faint = Color(red: 0.365, green: 0.400, blue: 0.451)

    // Nhấn
    static let accent = Color(red: 0.486, green: 0.361, blue: 1.000)      // #7C5CFF
    static let accent2 = Color(red: 0.208, green: 0.878, blue: 0.784)     // #35E0C8
    static let ok = Color(red: 0.239, green: 0.863, blue: 0.592)
    static let warn = Color(red: 1.000, green: 0.690, blue: 0.125)
    static let danger = Color(red: 1.000, green: 0.361, blue: 0.478)

    static var accentGradient: LinearGradient {
        LinearGradient(colors: [accent, accent2], startPoint: .leading, endPoint: .trailing)
    }

    static var backdrop: some View {
        ZStack {
            bg.ignoresSafeArea()
            RadialGradient(colors: [accent.opacity(0.16), .clear],
                           center: .topLeading, startRadius: 8, endRadius: 520)
                .ignoresSafeArea()
            RadialGradient(colors: [accent2.opacity(0.10), .clear],
                           center: .bottomTrailing, startRadius: 8, endRadius: 480)
                .ignoresSafeArea()
        }
    }
}

func ptMono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    .system(size: size, weight: weight, design: .monospaced)
}

func ptText(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    .system(size: size, weight: weight, design: .rounded)
}

// MARK: - Card

struct PTCard<Content: View>: View {
    var padding: CGFloat
    let content: Content

    init(padding: CGFloat = 14, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(PT.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(PT.stroke, lineWidth: 1)
            )
    }
}

// MARK: - Row

struct PTRow: View {
    let label: String
    let value: String
    var mono: Bool = false
    var tint: Color = PT.text
    var wrap: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(label)
                .font(ptText(12.5, .medium))
                .foregroundColor(PT.dim)
                .frame(width: 96, alignment: .leading)
            Text(value)
                .font(mono ? ptMono(12.5, .medium) : ptText(13, .medium))
                .foregroundColor(tint)
                .lineLimit(wrap ? nil : 1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct PTDivider: View {
    var body: some View {
        Rectangle().fill(PT.stroke).frame(height: 1)
    }
}

// MARK: - Badge

struct PTBadge: View {
    let text: String
    var color: Color = PT.accent
    var filled: Bool = false

    var body: some View {
        Text(text.uppercased())
            .font(ptMono(9.5, .bold))
            .tracking(0.8)
            .foregroundColor(filled ? PT.bg : color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(filled ? color : color.opacity(0.13))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(color.opacity(filled ? 0 : 0.30), lineWidth: 1)
            )
    }
}

// MARK: - Button

enum PTButtonStyle {
    case primary, ghost, danger
}

struct PTButton: View {
    let title: String
    var systemImage: String? = nil
    var style: PTButtonStyle = .primary
    var enabled: Bool = true
    let action: () -> Void

    private var textColor: Color {
        switch style {
        case .primary: return PT.bg
        case .ghost: return PT.text
        case .danger: return PT.danger
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let image = systemImage {
                    Image(systemName: image).font(.system(size: 12, weight: .bold))
                }
                Text(title).font(ptText(13.5, .semibold))
            }
            .foregroundColor(textColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                Group {
                    switch style {
                    case .primary: PT.accentGradient
                    case .ghost: PT.surfaceHi
                    case .danger: PT.danger.opacity(0.14)
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(style == .ghost ? PT.stroke : Color.clear, lineWidth: 1)
            )
            .opacity(enabled ? 1 : 0.35)
        }
        .disabled(!enabled)
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Section title

struct PTSectionTitle: View {
    let text: String
    var trailing: String? = nil

    var body: some View {
        HStack {
            Text(text.uppercased())
                .font(ptMono(10.5, .bold))
                .tracking(1.4)
                .foregroundColor(PT.faint)
            Spacer()
            if let trailing = trailing {
                Text(trailing)
                    .font(ptMono(10.5, .medium))
                    .foregroundColor(PT.faint)
            }
        }
        .padding(.horizontal, 4)
    }
}

// MARK: - Screen shell

struct PTScreen<Content: View>: View {
    let title: String
    let subtitle: String
    let content: Content

    init(title: String, subtitle: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(ptText(24, .heavy))
                        .foregroundColor(PT.text)
                    Text(subtitle)
                        .font(ptText(12, .medium))
                        .foregroundColor(PT.dim)
                }
                .padding(.top, 2)
                content
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
    }
}

// MARK: - Small helpers

struct PTKeyValueGrid: View {
    let items: [(String, String, Color)]

    var body: some View {
        VStack(spacing: 7) {
            ForEach(0..<items.count, id: \.self) { i in
                PTRow(label: items[i].0, value: items[i].1, mono: true, tint: items[i].2)
            }
        }
    }
}
