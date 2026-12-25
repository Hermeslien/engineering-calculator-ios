import Foundation

public enum Radix: Int, CaseIterable, Codable, Identifiable, Sendable {
    case bin = 2, oct = 8, dec = 10, hex = 16
    public var id: Int { rawValue }
    public var name: String {
        switch self {
        case .bin: return "BIN"
        case .oct: return "OCT"
        case .dec: return "DEC"
        case .hex: return "HEX"
        }
    }
}

public enum WordSize: Int, CaseIterable, Codable, Sendable { case w8 = 8, w16 = 16, w32 = 32, w64 = 64 }

public enum BaseOperator: String, CaseIterable, Codable, Sendable {
    case add = "+", subtract = "−", multiply = "×", divide = "÷", mod
    case and = "AND", or = "OR", xor = "XOR", shiftLeft = "«", shiftRight = "»"
}

/// 整數進位計算機。`bits` 只保留目前位元長度內的位元樣式，負數以二補數表示。
public struct BaseCalculator: Codable, Equatable, Sendable {
    public private(set) var bits: UInt64 = 0
    public private(set) var radix = Radix.dec
    public private(set) var size = WordSize.w32
    public private(set) var isSigned = true
    public private(set) var pending: BaseOperator?
    public private(set) var error: String?
    private var left: UInt64 = 0
    /// 下一個數字會開始新的輸入。
    private var startsNew = true
    /// 選了運算子之後是否已有第二個運算元。
    private var hasOperand = false

    public init() {}

    private var mask: UInt64 { UInt64.max >> UInt64(64 - size.rawValue) }

    private func signedValue(_ b: UInt64) -> Int64 {
        let s = Int64(64 - size.rawValue)
        return (Int64(bitPattern: b) << s) >> s
    }

    public var pendingText: String? { pending.map { "\(text(left, radix)) \($0.rawValue)" } }

    public func text(in r: Radix) -> String { text(bits, r) }

    private func text(_ b: UInt64, _ r: Radix) -> String {
        if r == .dec {
            return NumberFormat.minus(NumberFormat.group(isSigned ? String(signedValue(b)) : String(b)))
        }
        return NumberFormat.chunk(String(b, radix: r.rawValue, uppercase: true), r == .oct ? 3 : 4, " ")
    }

    public mutating func digit(_ d: Int) {
        guard (0..<radix.rawValue).contains(d) else { return }
        error = nil
        let old = startsNew ? 0 : bits
        guard let new = appending(d, to: old) else { error = "已達位數上限"; return }
        bits = new
        startsNew = false
        hasOperand = true
    }

    private func appending(_ d: Int, to old: UInt64) -> UInt64? {
        if radix == .dec, isSigned {
            let v = signedValue(old)
            let (p, o1) = v.multipliedReportingOverflow(by: 10)
            let (s, o2) = p.addingReportingOverflow(v < 0 ? -Int64(d) : Int64(d))
            let b = UInt64(bitPattern: s) & mask
            return o1 || o2 || signedValue(b) != s ? nil : b
        }
        let (p, o1) = old.multipliedReportingOverflow(by: UInt64(radix.rawValue))
        let (s, o2) = p.addingReportingOverflow(UInt64(d))
        return o1 || o2 || s > mask ? nil : s
    }

    public mutating func delete() {
        error = nil
        if radix == .dec, isSigned {
            bits = UInt64(bitPattern: signedValue(bits) / 10) & mask
        } else {
            bits /= UInt64(radix.rawValue)
        }
        startsNew = false
        hasOperand = true
    }

    public mutating func clear() {
        bits = 0; pending = nil; error = nil; startsNew = true; hasOperand = false
    }

    public mutating func invert() { unary(~bits) }
    public mutating func negate() { unary(0 &- bits) }

    private mutating func unary(_ b: UInt64) {
        error = nil
        bits = b & mask
        startsNew = true
        hasOperand = true
    }

    public mutating func choose(_ op: BaseOperator) {
        error = nil
        if pending != nil, hasOperand { resolve() }
        guard error == nil else { return }
        left = bits
        pending = op
        startsNew = true
        hasOperand = false
    }

    public mutating func equals() {
        error = nil
        resolve()
        startsNew = true
    }

    public mutating func select(_ r: Radix) { radix = r; startsNew = true; error = nil }

    public mutating func cycleSize() {
        let l = isSigned ? UInt64(bitPattern: signedValue(left)) : left
        let b = isSigned ? UInt64(bitPattern: signedValue(bits)) : bits
        size = size.next
        left = l & mask
        bits = b & mask
        startsNew = true
        error = nil
    }

    public mutating func toggleSigned() { isSigned.toggle(); startsNew = true; error = nil }

    private mutating func resolve() {
        guard let op = pending else { return }
        pending = nil
        hasOperand = false
        let (a, b) = (left, bits)
        switch op {
        case .add: bits = a &+ b
        case .subtract: bits = a &- b
        case .multiply: bits = a &* b
        case .and: bits = a & b
        case .or: bits = a | b
        case .xor: bits = a ^ b
        case .divide, .mod:
            guard b != 0 else { error = "不能除以 0"; startsNew = true; return }
            if isSigned {
                let (x, y) = (signedValue(a), signedValue(b))
                let r = op == .divide ? x.dividedReportingOverflow(by: y) : x.remainderReportingOverflow(dividingBy: y)
                // 最小值除以 −1 溢位時，商會繞回最小值，餘數為 0。
                bits = UInt64(bitPattern: r.partialValue)
            } else {
                bits = op == .divide ? a / b : a % b
            }
        case .shiftLeft, .shiftRight:
            guard b <= 64 else { error = "位移量須為 0–64"; startsNew = true; return }
            if op == .shiftLeft { bits = a << b }
            else { bits = isSigned ? UInt64(bitPattern: signedValue(a) >> Int64(b)) : a >> b }
        }
        bits &= mask
    }
}
