import CalcCore

enum KeyRole: Hashable {
    case action(CalcAction)
    case second, hyperbolic, constants
}

struct CalcKey: Hashable {
    let title: String
    let role: KeyRole
    var spoken: String?

    init(_ title: String, _ role: KeyRole, _ spoken: String? = nil) {
        self.title = title; self.role = role; self.spoken = spoken
    }

    /// 輸入符號；省略 `tokens` 時以標題為符號。
    static func type(_ title: String, _ tokens: String..., spoken: String? = nil) -> CalcKey {
        CalcKey(title, .action(.insert(tokens.isEmpty ? [title] : tokens)), spoken)
    }

    /// 函數鍵，會一併輸入左括號。
    static func function(_ title: String) -> CalcKey { type(title, title + "(") }
}

enum CalcKeys {
    static let numeric: [CalcKey] = [
        .type("7"), .type("8"), .type("9"), CalcKey("⌫", .action(.delete), "刪除"), CalcKey("AC", .action(.clear), "全部清除"),
        .type("4"), .type("5"), .type("6"), .type("×", spoken: "乘"), .type("÷", spoken: "除"),
        .type("1"), .type("2"), .type("3"), .type("+", spoken: "加"), .type("−", spoken: "減"),
        .type("0"), .type(".", spoken: "小數點"), .type("EXP", "ᴇ", spoken: "乘以十的次方"), .type("Ans", spoken: "上次答案"), CalcKey("=", .action(.equals), "等於"),
    ]

    static func functions(second: Bool, hyperbolic: Bool) -> [CalcKey] {
        let suffix = (hyperbolic ? "h" : "") + (second ? "⁻¹" : "")
        let trig = ["sin", "cos", "tan"].map { CalcKey.function($0 + suffix) }
        let shift = CalcKey("2nd", .second, "第二功能"), hyp = CalcKey("hyp", .hyperbolic, "雙曲函數")
        if second {
            return [shift, CalcKey("M+", .action(.memoryAdd)), CalcKey("M−", .action(.memorySubtract)), CalcKey("MC", .action(.memoryClear), "清除記憶"),
                    CalcKey("⇤", .action(.home), "移到開頭"), CalcKey("⇥", .action(.end), "移到結尾")]
                + trig + [.type("10ˣ", "1", "0", "^"), .type("eˣ", "e", "^"), .function("³√"),
                          .type("x³", "³"), .type("ʸ√"), .type("mod"), .function("gcd"), .type("e"), .type("⌊x⌋", "int(", spoken: "向下取整"),
                          hyp, .type("nPr", "P", spoken: "排列"), .type("Ran#", spoken: "亂數"), .type(",", spoken: "逗號"), CalcKey("M+", .action(.memoryAdd)), CalcKey("常數", .constants)]
        }
        return [shift, .type("(", spoken: "左括號"), .type(")", spoken: "右括號"), .type(",", spoken: "逗號"),
                CalcKey("◀", .action(.left), "游標左移"), CalcKey("▶", .action(.right), "游標右移")]
            + trig + [.function("log"), .function("ln"), .function("√"),
                      .type("x²", "²"), .type("xʸ", "^"), .type("x⁻¹", "⁻¹"), .type("n!", "!"), .type("π"), .type("|x|", "abs(", spoken: "絕對值"),
                      hyp, .type("nCr", "C", spoken: "組合"), .function("logₙ"), .type("%"), .type("MR", "M", spoken: "叫出記憶"), CalcKey("格式", .action(.cycleFormat), "切換結果格式")]
    }
}
