import Foundation

public enum AngleUnit: String, CaseIterable, Codable, Sendable {
    case deg = "DEG", rad = "RAD", gra = "GRA"

    /// 半圈在此單位下的數值。
    var halfTurn: Double {
        switch self {
        case .deg: return 180
        case .rad: return .pi
        case .gra: return 200
        }
    }
}

/// 算式以符號陣列表示，每個按鍵對應一個符號，例如 `["sin(", "3", "0", ")"]`。
public enum Token {
    public static let postfix: Set<String> = ["²", "³", "⁻¹", "!", "%"]
    public static let infix: Set<String> = ["+", "−", "×", "÷", "^", "ʸ√", "mod", "P", "C"]
    static let functions: Set<String> = [
        "(", "sin(", "cos(", "tan(", "sin⁻¹(", "cos⁻¹(", "tan⁻¹(",
        "sinh(", "cosh(", "tanh(", "sinh⁻¹(", "cosh⁻¹(", "tanh⁻¹(",
        "log(", "ln(", "logₙ(", "√(", "³√(", "abs(", "int(", "gcd(",
    ]
    static let values: Set<String> = ["π", "e", "Ans", "M", "Ran#"]
    static let constantPrefix = "k:"

    public static func constant(_ c: PhysicalConstant) -> String { constantPrefix + c.id }

    static func constant(in token: String) -> PhysicalConstant? {
        guard token.hasPrefix(constantPrefix) else { return nil }
        return PhysicalConstant.byID[String(token.dropFirst(constantPrefix.count))]
    }

    static func isDigit(_ t: String?) -> Bool {
        guard let t, t.count == 1, let c = t.first else { return false }
        return c == "." || ("0"..."9").contains(c)
    }

    static func startsOperand(_ t: String?) -> Bool {
        guard let t else { return false }
        return isDigit(t) || functions.contains(t) || values.contains(t) || constant(in: t) != nil
    }

    /// 顯示用文字；二元運算子前後加空白。
    public static func label(_ t: String) -> String {
        if let c = constant(in: t) { return c.symbol }
        return ["+", "−", "×", "÷", "mod", "P", "C"].contains(t) ? " \(t) " : t
    }
}

/// 遞迴下降剖析器。
///
/// 優先順序由低到高：加減 → 乘除與 mod → 排列組合 → 省略乘號的乘法 → 負號 → 次方（由右往左）→ 後置運算。
public struct Evaluator {
    private let tokens: [String]
    private let angle: AngleUnit
    private let ans: Double
    private let memory: Double
    private var i = 0

    public static func evaluate(_ tokens: [String], angle: AngleUnit = .deg, ans: Double = 0, memory: Double = 0) throws -> Double {
        var e = Evaluator(tokens: tokens, angle: angle, ans: ans, memory: memory)
        let v = try e.expression()
        if let rest = e.current { throw CalcError(rest == ")" ? "括號不成對" : "算式不完整") }
        if v.isNaN { throw CalcError("無法計算") }
        if v.isInfinite { throw CalcError("數值過大") }
        return v == 0 ? 0 : v
    }

    private init(tokens: [String], angle: AngleUnit, ans: Double, memory: Double) {
        self.tokens = tokens; self.angle = angle; self.ans = ans; self.memory = memory
    }

    private var current: String? { i < tokens.count ? tokens[i] : nil }

    private mutating func accept(_ t: String) -> Bool {
        guard current == t else { return false }
        i += 1
        return true
    }

    // MARK: 文法

    private mutating func expression() throws -> Double {
        var v = try term()
        while true {
            if accept("+") { v = Numerics.add(v, try term()) }
            else if accept("−") { v = Numerics.add(v, -(try term())) }
            else { return v }
        }
    }

    private mutating func term() throws -> Double {
        var v = try combination()
        while true {
            if accept("×") { v *= try combination() }
            else if accept("÷") { v = try Self.divide(v, try combination()) }
            else if accept("mod") {
                let b = try combination()
                guard b != 0 else { throw CalcError("不能除以 0") }
                v = Numerics.round15(v - b * floor(v / b))
            } else { return v }
        }
    }

    private mutating func combination() throws -> Double {
        var v = try implicitProduct()
        while true {
            if accept("P") { v = try Self.arrangements(v, try implicitProduct(), ordered: true) }
            else if accept("C") { v = try Self.arrangements(v, try implicitProduct(), ordered: false) }
            else { return v }
        }
    }

    private mutating func implicitProduct() throws -> Double {
        var v = try signed()
        while Token.startsOperand(current) { v *= try power() }
        return v
    }

    private mutating func signed() throws -> Double {
        if accept("−") { return -(try signed()) }
        if accept("+") { return try signed() }
        return try power()
    }

    private mutating func power() throws -> Double {
        var v = try atom()
        while let t = current {
            switch t {
            case "²": i += 1; v *= v
            case "³": i += 1; v = v * v * v
            case "⁻¹": i += 1; v = try Self.divide(1, v)
            case "!": i += 1; v = try Self.factorial(v)
            case "%": i += 1; v /= 100
            case "^": i += 1; return try Self.power(v, try signed())
            case "ʸ√": i += 1; return try Self.root(v, try signed())
            default: return v
            }
        }
        return v
    }

    private mutating func atom() throws -> Double {
        guard let t = current else { throw CalcError("算式不完整") }
        if Token.isDigit(t) { return try number() }
        if Token.functions.contains(t) {
            i += 1
            var args = [try expression()]
            while accept(",") { args.append(try expression()) }
            if !accept(")"), current != nil { throw CalcError("算式不完整") }
            return try call(t, args)
        }
        let value: Double
        switch t {
        case "π": value = .pi
        case "e": value = M_E
        case "Ans": value = ans
        case "M": value = memory
        case "Ran#": value = Double(Int.random(in: 0..<1000)) / 1000
        default:
            guard let c = Token.constant(in: t) else { throw CalcError("算式不完整") }
            value = c.value
        }
        i += 1
        return value
    }

    private mutating func digits() -> String {
        var s = ""
        while Token.isDigit(current) { s += tokens[i]; i += 1 }
        return s
    }

    private mutating func number() throws -> Double {
        var s = digits()
        guard s != ".", s.filter({ $0 == "." }).count <= 1 else { throw CalcError("數字格式錯誤") }
        if accept("ᴇ") {
            let sign = accept("−") ? "-" : ""
            if sign.isEmpty { _ = accept("+") }
            let e = digits()
            guard !e.isEmpty, !e.contains(".") else { throw CalcError("指數格式錯誤") }
            s += "e" + sign + e
        }
        if s.hasPrefix(".") { s = "0" + s }
        s = s.replacingOccurrences(of: ".e", with: "e")
        if s.hasSuffix(".") { s.removeLast() }
        guard let v = Double(s) else { throw CalcError("數字格式錯誤") }
        return v
    }

    // MARK: 函數

    private func call(_ f: String, _ a: [Double]) throws -> Double {
        let binary = f == "logₙ(" || f == "gcd("
        guard a.count == (binary ? 2 : 1) else {
            throw CalcError(binary ? "需要兩個引數，以逗號分隔" : "逗號位置錯誤")
        }
        let x = a[0]
        func inDomain(_ ok: Bool) throws { if !ok { throw CalcError("超出定義域") } }
        switch f {
        case "(": return x
        case "sin(": return sine(x)
        case "cos(": return cosine(x)
        case "tan(":
            let c = cosine(x)
            guard c != 0 else { throw CalcError("tan 在此角度無定義") }
            return Numerics.round15(sine(x) / c)
        case "sin⁻¹(": try inDomain(abs(x) <= 1); return fromRadians(asin(x))
        case "cos⁻¹(": try inDomain(abs(x) <= 1); return fromRadians(acos(x))
        case "tan⁻¹(": return fromRadians(atan(x))
        case "sinh(": return sinh(x)
        case "cosh(": return cosh(x)
        case "tanh(": return tanh(x)
        case "sinh⁻¹(": return asinh(x)
        case "cosh⁻¹(": try inDomain(x >= 1); return acosh(x)
        case "tanh⁻¹(": try inDomain(abs(x) < 1); return atanh(x)
        case "log(": try inDomain(x > 0); return log10(x)
        case "ln(": try inDomain(x > 0); return log(x)
        case "logₙ(":
            try inDomain(x > 0 && x != 1 && a[1] > 0)
            return Numerics.round15(log(a[1]) / log(x))
        case "√(": try inDomain(x >= 0); return x.squareRoot()
        case "³√(": return Numerics.round15(cbrt(x))
        case "abs(": return abs(x)
        case "int(": return floor(x)
        case "gcd(":
            guard Numerics.isInteger(x), Numerics.isInteger(a[1]) else { throw CalcError("gcd 需要整數") }
            var (m, n) = (abs(x), abs(a[1]))
            while n != 0 { (m, n) = (n, m.truncatingRemainder(dividingBy: n)) }
            return m
        default: throw CalcError("算式不完整")
        }
    }

    private func fromRadians(_ x: Double) -> Double { Numerics.round15(x / .pi * angle.halfTurn) }

    private func toRadians(_ x: Double) -> Double {
        angle == .rad ? x : x.truncatingRemainder(dividingBy: 2 * angle.halfTurn) / angle.halfTurn * .pi
    }

    /// 剛好落在 90° 倍數時傳回第幾象限軸，讓 sin 180° 等於 0。
    private func quarterTurn(_ x: Double) -> Int? {
        let q = x / (angle.halfTurn / 2), n = q.rounded()
        guard abs(q - n) < 1e-13 * max(1, abs(q)) else { return nil }
        let r = Int(n.truncatingRemainder(dividingBy: 4))
        return (r + 4) % 4
    }

    private func sine(_ x: Double) -> Double {
        if let q = quarterTurn(x) { return [0, 1, 0, -1][q] }
        return Numerics.round15(sin(toRadians(x)))
    }

    private func cosine(_ x: Double) -> Double {
        if let q = quarterTurn(x) { return [1, 0, -1, 0][q] }
        return Numerics.round15(cos(toRadians(x)))
    }

    private static func divide(_ a: Double, _ b: Double) throws -> Double {
        guard b != 0 else { throw CalcError("不能除以 0") }
        return a / b
    }

    private static func factorial(_ n: Double) throws -> Double {
        guard Numerics.isInteger(n), n >= 0 else { throw CalcError("階乘需要非負整數") }
        guard n <= 170 else { throw CalcError("數值過大") }
        return n < 2 ? 1 : (2...Int(n)).reduce(1.0) { $0 * Double($1) }
    }

    private static func arrangements(_ n: Double, _ r: Double, ordered: Bool) throws -> Double {
        guard Numerics.isInteger(n), Numerics.isInteger(r), r >= 0, n >= r else { throw CalcError("排列組合需要整數且 n ≥ r") }
        let count = ordered ? r : min(r, n - r)
        guard count <= 1e6 else { throw CalcError("數值過大") }
        var v = 1.0, k = 1.0
        while k <= count, v.isFinite {
            v = ordered ? v * (n - k + 1) : (v * (n - count + k) / k).rounded()
            k += 1
        }
        return v
    }

    private static func power(_ a: Double, _ b: Double) throws -> Double {
        if a == 0, b <= 0 { throw CalcError(b == 0 ? "0⁰ 無定義" : "不能除以 0") }
        if a < 0, !Numerics.isInteger(b) {
            let n = (1 / b).rounded()
            guard abs(1 / b - n) < 1e-9, abs(n.truncatingRemainder(dividingBy: 2)) == 1 else {
                throw CalcError("負數的此次方不是實數")
            }
            return -pow(-a, b)
        }
        return pow(a, b)
    }

    private static func root(_ n: Double, _ x: Double) throws -> Double {
        guard n != 0 else { throw CalcError("不能開 0 次方根") }
        if x < 0 {
            guard Numerics.isInteger(n), abs(n.truncatingRemainder(dividingBy: 2)) == 1 else {
                throw CalcError("負數沒有實數偶次方根")
            }
            return -Numerics.round15(pow(-x, 1 / n))
        }
        return Numerics.round15(try power(x, 1 / n))
    }
}
