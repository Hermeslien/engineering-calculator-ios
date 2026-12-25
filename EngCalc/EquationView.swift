import CalcCore
import SwiftUI

struct EquationView: View {
    @Environment(AppModel.self) private var model
    @FocusState private var focused: Int?

    private var solution: String {
        do { return try model.equations.kind.solve(model.equations.current).joined(separator: "\n") }
        catch { return (error as? CalcError)?.message ?? "無法計算" }
    }

    var body: some View {
        @Bindable var model = model
        let kind = model.equations.kind
        let columns = kind.columns
        VStack(spacing: 0) {
            ResultHeader(caption: kind.formula, result: solution)
            Form {
                Picker("類型", selection: $model.equations.kind) {
                    ForEach(EquationKind.allCases) { Text($0.rawValue).tag($0) }
                }
                Section("係數（可用分數，如 1/3）") {
                    Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                        GridRow { ForEach(columns, id: \.self) { Text($0).font(.subheadline) } }
                        ForEach(0..<kind.rows, id: \.self) { row in
                            GridRow {
                                ForEach(columns.indices, id: \.self) { col in
                                    field(row * columns.count + col, label: "第 \(row + 1) 列 \(columns[col])")
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    .id(kind)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func field(_ i: Int, label: String) -> some View {
        let text = Binding<String> {
            let values = model.equations.current
            return values.indices.contains(i) ? values[i] : ""
        } set: { new in
            if model.equations.current.indices.contains(i) { model.equations.current[i] = new }
        }
        return TextField("0", text: text)
            .keyboardType(.numbersAndPunctuation)
            .multilineTextAlignment(.center)
            .focused($focused, equals: i)
            .submitLabel(i + 1 < model.equations.current.count ? .next : .done)
            .onSubmit { focused = i + 1 < model.equations.current.count ? i + 1 : nil }
            .frame(minHeight: 44)
            .background(Color.numberKey, in: .rect(cornerRadius: 8))
            .accessibilityLabel(label)
    }
}
