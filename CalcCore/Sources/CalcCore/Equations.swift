import Foundation

public struct ComplexRoot: Equatable, Sendable {
    public let re, im: Double
    init(_ re: Double, _ im: Double = 0) { self.re = re; self.im = im }
}

public enum EquationKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case quadratic = "一元二次方程式", cubic = "一元三次方程式", linear2 = "二元一次聯立", linear3 = "三元一次聯立"
    public var id: String { rawValue }
    public var rows: Int { self == .linear2 ? 2 : self == .linear3 ? 3 : 1 }
    public var columns: [String] {
        switch self {
        case .quadratic: return ["a", "b", "c"]
        case .cubic: return ["a", "b", "c", "d"]
        case .linear2: return ["x", "y", "常數"]
        case .linear3: return ["x", "y", "z", "常數"]
        }
    }
    public var formula: String {
        switch self {
        case .quadratic: return "ax² + bx + c = 0"
        case .cubic: return "ax³ + bx² + cx + d = 0"
        case .linear2: return "各列：ax + by = 常數"
        case .linear3: return "各列：ax + by + cz = 常數"
        }
    }
    public var example: [String] {
        switch self {
        case .quadratic: return ["1", "-5", "6"]
        case .cubic: return ["1", "-6", "11", "-6"]
        case .linear2: return ["2", "1", "5", "1", "-1", "1"]
        case .linear3: return ["1", "1", "1", "6", "2", "-1", "1", "3", "1", "2", "-1", "2"]
        }
    }

    /// 由欄位文字求解，傳回逐行結果。
    public func solve(_ fields: [String]) throws -> [String] {
        let v = fields.compactMap(parseNumber), n = columns.count
        guard v.count == rows * n else { throw CalcError("請填入所有係數（可用分數，如 1/3）") }
        if rows > 1 {
            let matrix = (0..<rows).map { Array(v[$0 * n..<($0 + 1) * n]) }
            return zip(["x", "y", "z"], try Equations.linear(matrix)).map { "\($0) = \(Self.real($1))" }
        }
        let roots = try Equations.polynomial(v), sub = ["₁", "₂", "₃"]
        var lines = roots.enumerated().map { i, r in "x\(roots.count > 1 ? sub[i] : "") = \(Self.text(r))" }
        if roots.count < n - 1 { lines.append("（含重根）") }
        return lines
    }

    private static func snap(_ x: Double) -> Double { abs(x) < 1e-13 ? 0 : x }

    private static func real(_ value: Double) -> String {
        let x = snap(value), d = NumberFormat.decimal(x, digits: 10)
        // 小數位數已經很短時不必再附分數。
        let places = d.split(separator: ".").dropFirst().first?.count ?? 0
        guard places > 3, let f = NumberFormat.fraction(x), f.count < 9 else { return d }
        return "\(d)（\(f)）"
    }

    private static func text(_ r: ComplexRoot) -> String {
        guard r.im != 0 else { return real(r.re) }
        let re = snap(r.re), im = NumberFormat.decimal(abs(r.im), digits: 8) + " i"
        if re == 0 { return (r.im < 0 ? "−" : "") + im }
        return NumberFormat.decimal(re, digits: 8) + (r.im < 0 ? " − " : " + ") + im
    }
}

public enum Equations {
    /// 二次或三次方程式的根；重根只列一次。
    public static func polynomial(_ c: [Double]) throws -> [ComplexRoot] {
        guard c.count == 3 || c.count == 4, let a = c.first, a != 0 else { throw CalcError("最高次項係數不能為 0") }
        return c.count == 3 ? quadratic(a, c[1], c[2]) : cubic(c[1] / a, c[2] / a, c[3] / a)
    }

    private static func quadratic(_ a: Double, _ b: Double, _ c: Double) -> [ComplexRoot] {
        let d = Numerics.add(b * b, -4 * a * c)
        if d < 0 {
            let re = -b / 2 / a, im = (-d).squareRoot() / 2 / abs(a)
            return [ComplexRoot(re, im), ComplexRoot(re, -im)]
        }
        if d == 0 { return [ComplexRoot(-b / 2 / a)] }
        // 避免相近數相減造成的精度損失。
        let q = -(b + (b < 0 ? -1 : 1) * d.squareRoot()) / 2
        return [q / a, c / q].sorted(by: >).map { ComplexRoot($0) }
    }

    /// x³ + bx² + cx + d，化為 t³ + pt + q 後求解。
    private static func cubic(_ b: Double, _ c: Double, _ d: Double) -> [ComplexRoot] {
        let s = -b / 3, b3 = b * b * b
        let p = c - b * b / 3
        let q = 2 * b3 / 27 - b * c / 3 + d
        let p3 = p * p * p / 27, disc = q * q / 4 + p3
        if abs(p) <= 1e-13 * (abs(c) + b * b / 3), abs(q) <= 1e-13 * (2 * abs(b3) / 27 + abs(b * c) / 3 + abs(d)) {
            return [ComplexRoot(s)]
        }
        if abs(disc) <= 1e-13 * (q * q / 4 + abs(p3)) {
            return [s + 3 * q / p, s - 3 * q / 2 / p].sorted(by: >).map { ComplexRoot($0) }
        }
        if disc < 0 {
            let r = 2 * (-p / 3).squareRoot()
            let t = acos(max(-1, min(1, 3 * q / (p * r)))) / 3
            return (0..<3).map { s + r * cos(t - 2 * .pi * Double($0) / 3) }.sorted(by: >).map { ComplexRoot($0) }
        }
        let u = cbrt(-q / 2 - (q < 0 ? -1 : 1) * disc.squareRoot())
        let v = u == 0 ? 0 : -p / 3 / u
        let im = abs(u - v) * 3.0.squareRoot() / 2
        return [ComplexRoot(s + u + v), ComplexRoot(s - (u + v) / 2, im), ComplexRoot(s - (u + v) / 2, -im)]
    }

    /// 高斯－喬登消去法，以列比例選主元。每列最後一欄為常數項。
    public static func linear(_ matrix: [[Double]]) throws -> [Double] {
        var m = matrix
        let n = m.count
        var scale = m.map { row in max(row.dropLast().map { abs($0) }.max() ?? 0, .leastNormalMagnitude) }
        var rank = 0
        for col in 0..<n {
            guard let pivot = (rank..<n).max(by: { abs(m[$0][col]) / scale[$0] < abs(m[$1][col]) / scale[$1] }),
                  abs(m[pivot][col]) > 1e-12 * scale[pivot] else { continue }
            m.swapAt(rank, pivot)
            scale.swapAt(rank, pivot)
            for r in 0..<n where r != rank {
                let f = m[r][col] / m[rank][col]
                for k in col...n { m[r][k] = Numerics.add(m[r][k], -f * m[rank][k]) }
            }
            rank += 1
        }
        guard rank == n else {
            throw CalcError(m[rank...].contains { abs($0[n]) > 1e-10 } ? "無解" : "有無限多組解")
        }
        return (0..<n).map { m[$0][n] / m[$0][$0] }
    }
}
