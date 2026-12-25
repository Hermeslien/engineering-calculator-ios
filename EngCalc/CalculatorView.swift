import CalcCore
import SwiftUI
import UIKit

struct CalculatorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.verticalSizeClass) private var verticalSize
    @State private var second = false
    @State private var hyperbolic = false
    @State private var showsHistory = false
    @State private var showsConstants = false
    @State private var taps = 0

    var body: some View {
        let landscape = verticalSize == .compact
        VStack(spacing: 0) {
            display(compact: landscape)
            let pads = landscape ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 6))
            pads {
                KeyGrid(items: CalcKeys.functions(second: second, hyperbolic: hyperbolic), columns: 6) { key($0, size: 16) }
                KeyGrid(items: CalcKeys.numeric, columns: 5) { key($0, size: 23) }
            }
            .padding(landscape ? 6 : 10)
            .frame(maxHeight: landscape ? 220 : 480)
        }
        .background(Color.keypad.ignoresSafeArea())
        .sensoryFeedback(.impact(weight: .light), trigger: taps)
        .sheet(isPresented: $showsHistory) { HistorySheet() }
        .sheet(isPresented: $showsConstants) { ConstantsSheet() }
    }

    // MARK: 顯示區

    private func display(compact: Bool) -> some View {
        let state = model.calculator
        return VStack(alignment: .trailing, spacing: compact ? 0 : 4) {
            HStack(spacing: 4) {
                barButton(state.angle.rawValue, hint: "切換角度單位") { model.calculator.cycleAngle() }
                barButton(state.format.rawValue, hint: "切換結果格式") { model.calculator.perform(.cycleFormat) }
                if state.memory != 0 { Text("M").accessibilityLabel("記憶中有數值") }
                Spacer()
                barButton("歷史") { showsHistory = true }
                barButton("常數") { showsConstants = true }
            }
            .padding(.horizontal, -10)
            Spacer(minLength: 0)
            ExpressionLine(state: state, size: compact ? 18 : 24) { model.calculator.moveCursor(to: $0) }
            result(compact: compact)
        }
        .font(.system(size: 15, weight: .medium))
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.bottom, compact ? 4 : 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.brand.ignoresSafeArea(edges: [.top, .horizontal]))
    }

    private func barButton(_ title: String, hint: String = "", action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .frame(minWidth: 44, minHeight: verticalSize == .compact ? 32 : 44)
            .padding(.horizontal, 6)
            .contentShape(.rect)
            .buttonStyle(.plain)
            .accessibilityHint(hint)
    }

    @ViewBuilder
    private func result(compact: Bool) -> some View {
        let state = model.calculator
        if let error = state.error {
            Text(error)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Color(red: 1, green: 0.82, blue: 0.77))
                .frame(height: compact ? 34 : 58)
        } else {
            let text = state.displayValue.map(state.format.string) ?? " "
            Text(text)
                .font(.system(size: compact ? 28 : 50, weight: .medium).monospacedDigit())
                .foregroundStyle(state.isFinal ? .white : Color.onBrandMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.35)
                .frame(height: compact ? 34 : 58)
                .contextMenu {
                    Button("拷貝結果", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
                }
                .accessibilityLabel("結果 \(text)")
        }
    }

    // MARK: 按鍵

    private func key(_ key: CalcKey, size: CGFloat) -> some View {
        Button(key.title) { press(key) }
            .buttonStyle(KeyStyle(kind: kind(key), size: size))
            .accessibilityLabel(key.spoken ?? key.title)
            .accessibilityAddTraits(isActive(key) ? .isSelected : [])
    }

    private func isActive(_ key: CalcKey) -> Bool {
        (key.role == .second && second) || (key.role == .hyperbolic && hyperbolic)
    }

    private func kind(_ key: CalcKey) -> KeyStyle.Kind {
        if key.role == .action(.equals) { return .equals }
        if isActive(key) { return .active }
        guard CalcKeys.numeric.contains(key) else { return .function }
        return "0123456789.".contains(key.title) ? .number : .op
    }

    private func press(_ key: CalcKey) {
        taps += 1
        switch key.role {
        case .second: second.toggle(); return
        case .hyperbolic: hyperbolic.toggle(); return
        case .constants: showsConstants = true
        case .action(let action): model.calculator.perform(action)
        }
        second = false
        hyperbolic = false
    }
}

/// 可點選移動游標的算式列。
private struct ExpressionLine: View {
    let state: CalculatorState
    let size: CGFloat
    let onMove: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(0...state.tokens.count, id: \.self) { i in
                        Rectangle()
                            .fill(!state.isFinal && i == state.cursor ? Color(red: 1, green: 0.69, blue: 0.61) : .clear)
                            .frame(width: 2, height: size * 1.1)
                            .id(i)
                        if i < state.tokens.count {
                            Text(Token.label(state.tokens[i]))
                                .fixedSize()
                                .contentShape(.rect)
                                .onTapGesture { onMove(i + 1) }
                        }
                    }
                    if state.isFinal { Text(" =") }
                }
                .font(.system(size: size))
            }
            .defaultScrollAnchor(.trailing)
            .onChange(of: state.cursor) { _, new in proxy.scrollTo(new) }
        }
        .frame(height: size * 1.4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("算式 \(state.tokens.map(Token.label).joined())")
    }
}

private struct HistorySheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetScaffold(title: "歷史紀錄") {
            List {
                Section {
                    ForEach(model.calculator.history) { item in
                        Button {
                            model.calculator.recall(item)
                            dismiss()
                        } label: {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(item.expression)　\(item.angle.rawValue)").font(.subheadline).foregroundStyle(.secondary)
                                Text(NumberFormat.decimal(item.value)).font(.title3.monospacedDigit()).foregroundStyle(Color.primary)
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                } footer: {
                    Text("""
                    \(model.calculator.history.isEmpty ? "按下「=」後，算式會記在這裡。" : "點選一筆可重新編輯。")
                    省略乘號的乘法會先算：1÷2π 等於 1÷(2π)。連續次方由右往左算：2^3^2 等於 512。
                    """)
                }
            }
            .toolbar {
                if !model.calculator.history.isEmpty {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("清除", role: .destructive) { model.calculator.clearHistory() }
                    }
                }
            }
        }
    }
}

private struct ConstantsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetScaffold(title: "物理常數") {
            List {
                Section {
                    ForEach(PhysicalConstant.all) { c in
                        Button {
                            model.calculator.perform(.insert([Token.constant(c)]))
                            dismiss()
                        } label: {
                            HStack {
                                Text(c.symbol).font(.title3).frame(width: 36, alignment: .leading)
                                VStack(alignment: .leading) {
                                    Text(c.name)
                                    Text("\(NumberFormat.decimal(c.value)) \(c.unit)").font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            .foregroundStyle(Color.primary)
                        }
                    }
                } footer: {
                    Text("數值採 CODATA 2022，點選即可插入算式。")
                }
            }
        }
    }
}
