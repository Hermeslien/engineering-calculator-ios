import Foundation

public struct HistoryItem: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let tokens: [String]
    public let value: Double
    public let angle: AngleUnit
    /// 計算當時的 Ans，重新編輯時還原，算式才會得到相同結果。
    public let previousAns: Double

    public var expression: String { tokens.map(Token.label).joined() }
}

public enum CalcAction: Hashable, Sendable {
    case insert([String])
    case equals, clear, delete, left, right, home, end
    case cycleFormat, memoryAdd, memorySubtract, memoryClear
}

/// 計算分頁的完整狀態，不依賴 UI。
public struct CalculatorState: Codable, Equatable, Sendable {
    public private(set) var tokens: [String] = []
    /// 游標位置：0 到 `tokens.count`。
    public private(set) var cursor = 0
    /// 剛按下等號，畫面顯示的是最終結果。
    public private(set) var isFinal = false
    public private(set) var angle = AngleUnit.deg
    public private(set) var format = ResultFormat.decimal
    public private(set) var ans = 0.0
    public private(set) var memory = 0.0
    public private(set) var history: [HistoryItem] = []
    public private(set) var error: String?

    public static let historyLimit = 60
    public init() {}

    /// 要顯示的值：最終結果，或輸入中的即時預覽；算式未完成時為 nil。
    public var displayValue: Double? {
        if isFinal { return ans }
        if tokens.isEmpty { return 0 }
        if tokens.contains("Ran#") { return nil }
        return try? evaluate()
    }

    public mutating func perform(_ action: CalcAction) {
        error = nil
        switch action {
        case .insert(let new): new.forEach { insert($0) }
        case .equals: _ = commit()
        case .clear: tokens = []; cursor = 0; isFinal = false
        case .delete:
            resumeEditing()
            if cursor > 0 { cursor -= 1; tokens.remove(at: cursor) }
        case .left:
            if isFinal { resumeEditing() } else { cursor = max(0, cursor - 1) }
        case .right:
            if isFinal { resumeEditing(); cursor = 0 } else { cursor = min(tokens.count, cursor + 1) }
        case .home: resumeEditing(); cursor = 0
        case .end: resumeEditing(); cursor = tokens.count
        case .cycleFormat: format = format.next
        case .memoryAdd: addToMemory(1)
        case .memorySubtract: addToMemory(-1)
        case .memoryClear: memory = 0
        }
    }

    public mutating func moveCursor(to index: Int) {
        error = nil
        isFinal = false
        cursor = min(max(0, index), tokens.count)
    }

    public mutating func cycleAngle() {
        error = nil
        resumeEditing()
        angle = angle.next
    }

    public mutating func recall(_ item: HistoryItem) {
        error = nil
        tokens = item.tokens
        cursor = tokens.count
        isFinal = false
        angle = item.angle
        ans = item.previousAns
    }

    public mutating func clearHistory() { history = [] }

    private func evaluate() throws -> Double {
        try Evaluator.evaluate(tokens, angle: angle, ans: ans, memory: memory)
    }

    private mutating func resumeEditing() {
        if isFinal { isFinal = false; cursor = tokens.count }
    }

    private mutating func insert(_ t: String) {
        let continues = Token.postfix.contains(t) || Token.infix.contains(t)
        if isFinal {
            isFinal = false
            tokens = continues ? ["Ans"] : []
            cursor = tokens.count
        } else if tokens.isEmpty, continues, t != "−" {
            tokens = ["Ans"]
            cursor = 1
        }
        tokens.insert(t, at: cursor)
        cursor += 1
    }

    private mutating func commit() -> Bool {
        if isFinal { return true }
        guard !tokens.isEmpty else { return false }
        do {
            let v = try evaluate()
            history.insert(HistoryItem(id: UUID(), tokens: tokens, value: v, angle: angle, previousAns: ans), at: 0)
            if history.count > Self.historyLimit { history.removeLast() }
            ans = v
            isFinal = true
            cursor = tokens.count
            return true
        } catch {
            self.error = (error as? CalcError)?.message ?? "無法計算"
            return false
        }
    }

    private mutating func addToMemory(_ sign: Double) {
        if commit() { memory = Numerics.add(memory, sign * ans) }
    }
}

extension CaseIterable where Self: Equatable {
    /// 循環到下一個選項。
    public var next: Self {
        let all = Array(Self.allCases)
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}
