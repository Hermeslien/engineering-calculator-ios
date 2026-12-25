import SwiftUI
import UIKit

extension Color {
    private init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }

    static let brand = Color(light: 0x1B3CCB, dark: 0x182C8C)
    static let brandText = Color(light: 0x1B3CCB, dark: 0xA9B8FF)
    static let onBrandMuted = Color(light: 0xD3DBFF, dark: 0xD3DBFF)
    static let keypad = Color(light: 0xFFFFFF, dark: 0x101116)
    static let numberKey = Color(light: 0xEEEDEA, dark: 0x23252E)
    static let operatorKey = Color(light: 0xDFE4FB, dark: 0x2A3260)
    static let outline = Color(light: 0xD5D4D0, dark: 0x383B47)
    static let equalsKey = Color(light: 0xD2351B, dark: 0xD2351B)
}

struct KeyStyle: ButtonStyle {
    enum Kind { case number, op, function, equals, active }
    let kind: Kind
    var size: CGFloat = 22
    @Environment(\.isEnabled) private var isEnabled

    private var background: Color {
        switch kind {
        case .number: return .numberKey
        case .op: return .operatorKey
        case .function: return .keypad
        case .equals: return .equalsKey
        case .active: return .brand
        }
    }

    private var foreground: Color {
        switch kind {
        case .number: return .primary
        case .op, .function: return .brandText
        case .equals, .active: return .white
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size, weight: .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(foreground)
            .background(background, in: .rect(cornerRadius: 10))
            .overlay {
                if kind == .function { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.outline) }
            }
            .contentShape(.rect)
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.3)
    }
}

/// 等寬等高的按鍵格。
struct KeyGrid<Item: Hashable, Cell: View>: View {
    let items: [Item]
    let columns: Int
    @ViewBuilder let cell: (Item) -> Cell

    var body: some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            ForEach(Array(stride(from: 0, to: items.count, by: columns)), id: \.self) { start in
                GridRow {
                    ForEach(start..<min(start + columns, items.count), id: \.self) { cell(items[$0]) }
                }
            }
        }
    }
}

/// 換算與方程式頁共用的結果區。
struct ResultHeader: View {
    let caption: String
    let result: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(caption).font(.subheadline).foregroundStyle(Color.onBrandMuted)
            Text(result)
                .font(.system(size: 30, weight: .medium).monospacedDigit())
                .foregroundStyle(.white)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Color.brand.ignoresSafeArea(edges: [.top, .horizontal]))
    }
}

struct SheetScaffold<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("關閉") { dismiss() } }
                }
        }
        .presentationDetents([.medium, .large])
    }
}
