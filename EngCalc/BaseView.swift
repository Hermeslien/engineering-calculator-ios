import CalcCore
import SwiftUI

struct BaseView: View {
    private enum Key: Hashable { case digit(Int), op(BaseOperator), not, negate, delete, clear }

    private static let keys: [Key] = (10...15).map { .digit($0) }
        + [.op(.and), .op(.or), .op(.xor), .not, .op(.shiftLeft), .op(.shiftRight)]
        + [.digit(7), .digit(8), .digit(9), .op(.mod), .delete, .clear]
        + [.digit(4), .digit(5), .digit(6), .op(.multiply), .op(.divide), .negate]
        + [.digit(1), .digit(2), .digit(3), .op(.add), .op(.subtract), .digit(0)]

    @Environment(AppModel.self) private var model
    @Environment(\.verticalSizeClass) private var verticalSize
    @State private var taps = 0

    var body: some View {
        let compact = verticalSize == .compact
        VStack(spacing: 0) {
            display(compact: compact)
            VStack(spacing: 6) {
                KeyGrid(items: Self.keys, columns: 6, cell: key)
                Button("=") { taps += 1; model.base.equals() }
                    .buttonStyle(KeyStyle(kind: .equals))
                    .frame(maxHeight: compact ? 32 : 52)
                    .accessibilityLabel("等於")
            }
            .padding(compact ? 6 : 10)
            .frame(maxHeight: compact ? 210 : 370)
        }
        .background(Color.keypad.ignoresSafeArea())
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
    }

    private func display(compact: Bool) -> some View {
        let base = model.base
        let columns = Array(repeating: GridItem(.flexible(), spacing: 16), count: compact ? 2 : 1)
        return VStack(spacing: 0) {
            HStack(spacing: 16) {
                Button("\(base.size.rawValue) 位元") { model.base.cycleSize() }.accessibilityHint("切換位元長度")
                Button(base.isSigned ? "有號" : "無號") { model.base.toggleSigned() }.accessibilityHint("切換有號或無號")
                Spacer()
                Text(base.error ?? base.pendingText ?? "").lineLimit(1).minimumScaleFactor(0.6)
            }
            .font(.system(size: 15, weight: .medium))
            .buttonStyle(.plain)
            .frame(minHeight: compact ? 30 : 44)
            Spacer(minLength: 0)
            LazyVGrid(columns: columns, spacing: compact ? 0 : 6) {
                ForEach(Radix.allCases) { row($0, compact: compact) }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.brand.ignoresSafeArea(edges: [.top, .horizontal]))
    }

    private func row(_ radix: Radix, compact: Bool) -> some View {
        let selected = model.base.radix == radix
        let text = model.base.text(in: radix)
        return Button { model.base.select(radix) } label: {
            HStack {
                Text(radix.name).font(.system(size: 14, weight: .medium)).frame(width: 40, alignment: .leading)
                Text(text)
                    .font(.system(size: text.count > 26 ? 15 : selected ? 26 : 20).monospacedDigit())
                    .lineLimit(text.count > 26 ? 2 : 1)
                    .minimumScaleFactor(0.5)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .foregroundStyle(selected ? .white : Color.onBrandMuted)
            .padding(.horizontal, 8)
            .frame(minHeight: compact ? 34 : 46)
            .background(.white.opacity(selected ? 0.14 : 0), in: .rect(cornerRadius: 8))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -8)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private func key(_ key: Key) -> some View {
        let (title, spoken, isDigit) = describe(key)
        Button(title) { press(key) }
            .buttonStyle(KeyStyle(kind: isDigit ? .number : .op, size: isDigit ? 22 : 16))
            .disabled(isDisabled(key))
            .accessibilityLabel(spoken)
    }

    private func isDisabled(_ key: Key) -> Bool {
        if case .digit(let d) = key { return d >= model.base.radix.rawValue }
        return false
    }

    private func describe(_ key: Key) -> (title: String, spoken: String, isDigit: Bool) {
        switch key {
        case .digit(let d):
            let s = String(d, radix: 16, uppercase: true)
            return (s, s, true)
        case .op(let o):
            let spoken: [BaseOperator: String] = [.shiftLeft: "左移", .shiftRight: "右移", .add: "加", .subtract: "減", .multiply: "乘", .divide: "除"]
            return (o.rawValue, spoken[o] ?? o.rawValue, false)
        case .not: return ("NOT", "NOT", false)
        case .negate: return ("±", "變號", false)
        case .delete: return ("⌫", "刪除", false)
        case .clear: return ("AC", "全部清除", false)
        }
    }

    private func press(_ key: Key) {
        taps += 1
        switch key {
        case .digit(let d): model.base.digit(d)
        case .op(let o): model.base.choose(o)
        case .not: model.base.invert()
        case .negate: model.base.negate()
        case .delete: model.base.delete()
        case .clear: model.base.clear()
        }
    }
}
