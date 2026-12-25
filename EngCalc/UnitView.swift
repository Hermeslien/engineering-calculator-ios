import CalcCore
import SwiftUI

struct UnitView: View {
    @Environment(AppModel.self) private var model
    @FocusState private var focused: Bool

    private var category: UnitCategory { UnitCategory.all[model.units.category] }

    private func converted(to unit: Int) -> String? {
        parseNumber(model.units.text)
            .flatMap { category.convert($0, from: model.units.from, to: unit) }
            .map { NumberFormat.decimal($0, digits: 10) }
    }

    var body: some View {
        @Bindable var model = model
        let value = parseNumber(model.units.text)
        let target = category.units[model.units.to].name
        VStack(spacing: 0) {
            ResultHeader(
                caption: value.map { "\(NumberFormat.decimal($0)) \(category.units[model.units.from].name) =" } ?? " ",
                result: converted(to: model.units.to).map { "\($0) \(target)" } ?? (value == nil ? "請輸入數字" : "低於絕對零度")
            )
            Form {
                Section {
                    Picker("類別", selection: Binding { model.units.category } set: { model.units.select(category: $0) }) {
                        ForEach(UnitCategory.all.indices, id: \.self) { Text(UnitCategory.all[$0].name).tag($0) }
                    }
                    LabeledContent("數值") {
                        TextField("數值", text: $model.units.text)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                            .focused($focused)
                            .submitLabel(.done)
                    }
                    Picker("來源單位", selection: Binding { model.units.from } set: { model.units.select(from: $0) }) {
                        ForEach(category.units.indices, id: \.self) { Text(category.units[$0].name).tag($0) }
                    }
                }
                Section("所有單位（點選設為目標）") {
                    ForEach(category.units.indices, id: \.self) { i in
                        let selected = i == model.units.to
                        Button { model.units.to = i } label: {
                            HStack {
                                Text(category.units[i].name)
                                Spacer()
                                Text(converted(to: i) ?? "—").monospacedDigit()
                            }
                            .fontWeight(selected ? .semibold : .regular)
                            .foregroundStyle(selected ? Color.brandText : .primary)
                        }
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }
}
