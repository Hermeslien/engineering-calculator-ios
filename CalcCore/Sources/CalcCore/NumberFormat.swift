import Foundation

public enum ResultFormat: String, CaseIterable, Codable, Sendable {
    case decimal = "小數", fraction = "分數", scientific = "科學", engineering = "工程", dms = "度分秒"

    public func string(_ x: Double) -> String {
        switch self {
        case .decimal: return NumberFormat.decimal(x)
        case .fraction: return NumberFormat.fraction(x) ?? NumberFormat.decimal(x)
        case .scientific: return NumberFormat.scientific(x)
        case .engineering: return NumberFormat.engineering(x)
        case .dms: return abs(x) < 1e9 ? NumberFormat.dms(x) : NumberFormat.decimal(x)
        }
    }
}

public enum NumberFormat {
    public static func decimal(_ x: Double, digits: Int = 12) -> String {
        let a = abs(x)
        if a == 0 { return "0" }
        if a >= 1e12 || a < 1e-6 { return scientific(x, digits: min(digits, 10)) }
        let places = max(0, min(20, digits - 1 - Int(floor(log10(a)))))
        return minus(group(trim(String(format: "%.\(places)f", x))))
    }

    public static func scientific(_ x: Double, digits: Int = 10) -> String {
        if x == 0 { return "0" }
        let (m, e) = split(x, digits)
        return power(trim(m), e)
    }

    /// 指數固定為 3 的倍數，並附 SI 字首。
    public static func engineering(_ x: Double) -> String {
        if x == 0 { return "0" }
        let (m, e) = split(x, 10)
        let exponent = Int(floor(Double(e) / 3)) * 3, shift = e - exponent
        let mantissa = trim(String(format: "%.\(9 - shift)f", (Double(m) ?? 0) * pow(10, Double(shift))))
        guard exponent != 0 else { return minus(mantissa) }
        let prefixes = [-15: "f", -12: "p", -9: "n", -6: "μ", -3: "m", 3: "k", 6: "M", 9: "G", 12: "T", 15: "P"]
        return power(mantissa, exponent) + (prefixes[exponent].map { "（\($0)）" } ?? "")
    }

    /// 以連分數找最簡分數；不是簡單分數時傳回 nil。
    public static func fraction(_ x: Double) -> String? {
        guard x.isFinite, !Numerics.isInteger(x) else { return nil }
        let target = abs(x)
        var a = target, (h, h0) = (1.0, 0.0), (k, k0) = (0.0, 1.0)
        for _ in 0..<30 {
            let f = floor(a)
            (h, h0) = (f * h + h0, h)
            (k, k0) = (f * k + k0, k)
            if k > 99_999 || h > 1e9 { return nil }
            if abs(h / k - target) <= 1e-13 * max(target, 1e-3) {
                return k == 1 ? nil : "\(x < 0 ? "−" : "")\(Int(h))/\(Int(k))"
            }
            a = 1 / (a - f)
        }
        return nil
    }

    public static func dms(_ x: Double) -> String {
        let hundredths = Int((abs(x) * 360_000).rounded())
        let d = hundredths / 360_000, m = hundredths / 6000 % 60
        let s = trim(String(format: "%.2f", Double(hundredths % 6000) / 100))
        return "\(x < 0 && hundredths > 0 ? "−" : "")\(d)° \(m)′ \(s)″"
    }

    static func group(_ s: String) -> String {
        let negative = s.hasPrefix("-")
        let parts = s.drop { $0 == "-" }.split(separator: ".", omittingEmptySubsequences: false)
        return (negative ? "-" : "") + chunk(String(parts[0]), 3, ",") + (parts.count > 1 ? "." + parts[1] : "")
    }

    /// 由右往左每 `size` 個字元插入分隔符號。
    static func chunk(_ s: String, _ size: Int, _ separator: String) -> String {
        var out = ""
        for (i, c) in s.enumerated() {
            if i > 0, (s.count - i) % size == 0 { out += separator }
            out.append(c)
        }
        return out
    }

    static func minus(_ s: String) -> String { s.replacingOccurrences(of: "-", with: "−") }

    private static func trim(_ s: String) -> String {
        guard s.contains(".") else { return s }
        var t = s
        while t.hasSuffix("0") { t.removeLast() }
        if t.hasSuffix(".") { t.removeLast() }
        return t
    }

    private static func split(_ x: Double, _ digits: Int) -> (String, Int) {
        let p = String(format: "%.\(digits - 1)e", x).components(separatedBy: "e")
        return (p[0], Int(p[1]) ?? 0)
    }

    private static func power(_ mantissa: String, _ e: Int) -> String {
        let up: [Character: Character] = ["-": "⁻", "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹"]
        return minus(mantissa) + " × 10" + String(String(e).compactMap { up[$0] })
    }
}
