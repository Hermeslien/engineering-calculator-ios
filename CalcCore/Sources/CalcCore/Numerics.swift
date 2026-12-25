import Foundation

/// 可直接顯示給使用者的計算錯誤。
public struct CalcError: Error, Equatable {
    public let message: String
    public init(_ message: String) { self.message = message }
}

enum Numerics {
    /// 四捨五入到 15 位有效數字，消除二進位浮點尾差。
    static func round15(_ x: Double) -> Double {
        x.isFinite ? Double(String(format: "%.14e", x)) ?? x : x
    }

    /// 加法後依較大運算元的精度捨入，使 100.3 − 100 − 0.3 等於 0。
    static func add(_ a: Double, _ b: Double) -> Double {
        let sum = a + b
        let largest = max(abs(a), abs(b))
        guard largest > 0, sum.isFinite else { return sum }
        let digits = 14 - Int(floor(log10(largest)))
        guard (0...100).contains(digits) else { return sum }
        return Double(String(format: "%.\(digits)f", sum)) ?? sum
    }

    static func isInteger(_ x: Double) -> Bool { x.isFinite && x == x.rounded() }
}
