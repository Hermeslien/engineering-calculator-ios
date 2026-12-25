import CalcCore
import Foundation
import Observation

enum AppTab: String, Codable { case calculator, base, units, equations }

/// 全 App 狀態；任何變更都寫入 UserDefaults，下次開啟時還原。
@Observable
final class AppModel {
    var tab = AppTab.calculator { didSet { save(tab, "tab") } }
    var calculator = CalculatorState() { didSet { save(calculator, "calculator") } }
    var base = BaseCalculator() { didSet { save(base, "base") } }
    var units = UnitSelection() { didSet { save(units, "units") } }
    var equations = EquationInput() { didSet { save(equations, "equations") } }

    init() {
        if let v = Self.load(AppTab.self, "tab") { tab = v }
        if let v = Self.load(CalculatorState.self, "calculator") { calculator = v }
        if let v = Self.load(BaseCalculator.self, "base") { base = v }
        if let v = Self.load(UnitSelection.self, "units"), v.isValid { units = v }
        if let v = Self.load(EquationInput.self, "equations"), v.isValid { equations = v }
    }

    private func save<T: Encodable>(_ value: T, _ key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    private static func load<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
}

struct UnitSelection: Codable {
    var category = 0
    var text = "1"
    var from = 0
    var to = 1

    var isValid: Bool {
        guard UnitCategory.all.indices.contains(category) else { return false }
        let units = UnitCategory.all[category].units.indices
        return units.contains(from) && units.contains(to)
    }

    mutating func select(category new: Int) {
        guard new != category else { return }
        category = new
        from = 0
        to = 1
    }

    mutating func select(from new: Int) {
        if new == to { to = from }
        from = new
    }
}

struct EquationInput: Codable {
    var kind = EquationKind.quadratic
    private var fields = Dictionary(uniqueKeysWithValues: EquationKind.allCases.map { ($0.rawValue, $0.example) })

    var isValid: Bool {
        EquationKind.allCases.allSatisfy { fields[$0.rawValue]?.count == $0.rows * $0.columns.count }
    }

    var current: [String] {
        get { fields[kind.rawValue] ?? kind.example }
        set { fields[kind.rawValue] = newValue }
    }
}
