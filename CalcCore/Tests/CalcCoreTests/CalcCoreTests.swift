import XCTest
@testable import CalcCore

final class EvaluatorTests: XCTestCase {
    private func ev(_ s: String, _ angle: AngleUnit = .deg) throws -> Double {
        try Evaluator.evaluate(s.split(separator: " ").map(String.init), angle: angle, ans: 5, memory: 2)
    }

    func testValues() throws {
        let cases: [(String, Double)] = [
            ("1 + 2 × 3", 7), ("0 . 1 + 0 . 2", 0.3), ("1 0 0 . 3 − 1 0 0 − 0 . 3", 0),
            ("− 2 ^ 2", -4), ("2 ^ 3 ^ 2", 512), ("2 ^ − 1", 0.5), ("1 ÷ 2 π", 1 / (2 * .pi)),
            ("sin( 1 8 0 )", 0), ("sin( 3 0", 0.5), ("cos( 6 0", 0.5), ("tan( 4 5", 1), ("sin( − 9 0", -1),
            ("sin⁻¹( . 5", 30), ("logₙ( 2 , 8 )", 3), ("log( 1 0 0 0", 3), ("5 !", 120), ("0 !", 1),
            ("1 0 C 3", 120), ("5 P 2", 20), ("3 ʸ√ 8", 2), ("( − 8 ) ^ ( 1 ÷ 3 )", -2),
            ("1 ᴇ − 3", 0.001), ("2 . ᴇ 3", 2000), ("5 0 %", 0.5), ("Ans ²", 25), ("M × 3", 6),
            ("gcd( 1 2 , 1 8", 6), ("− 7 mod 3", 2), ("2 ( 3 + 4 )", 14), ("2 ÷ − 4", -0.5),
            ("sinh( 1", sinh(1)), ("k:g × 2", 19.6133),
        ]
        for (s, expected) in cases { XCTAssertEqual(try ev(s), expected, accuracy: 1e-12, s) }
        XCTAssertEqual(try ev("sin( π ÷ 6", .rad), 0.5, accuracy: 1e-14)
        XCTAssertEqual(try ev("cos( π ÷ 2", .rad), 0)
        XCTAssertEqual(try ev("sin( 1 0 0", .gra), 1)
    }

    func testErrors() {
        for s in ["1 ÷ 0", "tan( 9 0", "( 1 + 2 ) )", "√( − 1", "3 +", "1 . 2 . 3", "1 7 1 !", "sin( 1 , 2", "gcd( 4", "0 ^ 0", "1 ᴇ 9 9 9"] {
            XCTAssertThrowsError(try ev(s), s) { XCTAssertTrue($0 is CalcError) }
        }
    }
}

final class FormatTests: XCTestCase {
    func testFormats() {
        XCTAssertEqual(NumberFormat.decimal(-1234567.891), "−1,234,567.891")
        XCTAssertEqual(NumberFormat.decimal(1.0 / 3), "0.333333333333")
        XCTAssertEqual(NumberFormat.decimal(2.5e-7), "2.5 × 10⁻⁷")
        XCTAssertEqual(NumberFormat.decimal(1e12), "1 × 10¹²")
        XCTAssertEqual(NumberFormat.engineering(47000), "47 × 10³（k）")
        XCTAssertEqual(NumberFormat.engineering(45.5), "45.5")
        XCTAssertEqual(NumberFormat.fraction(-0.75), "−3/4")
        XCTAssertNil(NumberFormat.fraction(.pi))
        XCTAssertEqual(NumberFormat.dms(45.5), "45° 30′ 0″")
        XCTAssertEqual(NumberFormat.dms(-0.75), "−0° 45′ 0″")
    }

    func testParseNumber() {
        XCTAssertEqual(parseNumber("1/4"), 0.25)
        XCTAssertEqual(parseNumber(" −1,000 "), -1000)
        XCTAssertEqual(parseNumber("1.5e3"), 1500)
        for s in ["", "abc", "1/0", "nan", "1/2/3"] { XCTAssertNil(parseNumber(s), s) }
    }
}

final class CalculatorStateTests: XCTestCase {
    private func type(_ c: inout CalculatorState, _ s: String) { s.split(separator: " ").forEach { c.perform(.insert([String($0)])) } }

    func testContinueFromAnsAndRecall() {
        var c = CalculatorState()
        type(&c, "2 + 3"); c.perform(.equals)
        XCTAssertEqual(c.ans, 5)
        type(&c, "× 4")
        XCTAssertEqual(c.tokens, ["Ans", "×", "4"])
        XCTAssertEqual(c.displayValue, 20)
        c.perform(.equals)
        c.recall(c.history[0])
        XCTAssertEqual(c.displayValue, 20)
    }

    func testEditingAndErrors() {
        var c = CalculatorState()
        type(&c, "1 2"); c.perform(.left); type(&c, "5")
        XCTAssertEqual(c.tokens, ["1", "5", "2"])
        c.perform(.delete)
        XCTAssertEqual(c.tokens, ["1", "2"])
        c.perform(.end); type(&c, "÷ 0"); c.perform(.equals)
        XCTAssertEqual(c.error, "不能除以 0")
        XCTAssertTrue(c.history.isEmpty)
        XCTAssertNil(c.displayValue)
    }

    func testMemoryAndCoding() throws {
        var c = CalculatorState()
        type(&c, "8"); c.perform(.memoryAdd); c.perform(.clear); type(&c, "3"); c.perform(.memorySubtract)
        XCTAssertEqual(c.memory, 5)
        XCTAssertEqual(try JSONDecoder().decode(CalculatorState.self, from: JSONEncoder().encode(c)), c)
    }
}

final class BaseCalculatorTests: XCTestCase {
    private func enter(_ c: inout BaseCalculator, _ s: String) { s.forEach { c.digit($0.hexDigitValue!) } }

    func testTwosComplement() {
        var c = BaseCalculator()
        enter(&c, "255"); c.invert()
        XCTAssertEqual(c.text(in: .hex), "FFFF FF00")
        XCTAssertEqual(c.text(in: .dec), "−256")
        c.toggleSigned()
        XCTAssertEqual(c.text(in: .dec), "4,294,967,040")
    }

    func testArithmeticAndLimits() {
        var c = BaseCalculator()
        enter(&c, "12"); c.choose(.add); enter(&c, "3"); c.choose(.multiply); enter(&c, "2"); c.equals()
        XCTAssertEqual(c.text(in: .dec), "30")
        c.clear(); for _ in 0..<3 { c.cycleSize() }
        XCTAssertEqual(c.size, .w16)
        enter(&c, "32767"); c.choose(.add); enter(&c, "1"); c.equals()
        XCTAssertEqual(c.text(in: .dec), "−32,768")
        c.choose(.divide); enter(&c, "1"); c.negate(); c.equals()
        XCTAssertEqual(c.text(in: .dec), "−32,768")
        c.clear(); enter(&c, "32768")
        XCTAssertEqual(c.error, "已達位數上限")
        XCTAssertEqual(c.text(in: .dec), "3,276")
        c.choose(.divide); enter(&c, "0"); c.equals()
        XCTAssertEqual(c.error, "不能除以 0")
    }

    func test64BitExtremes() {
        var c = BaseCalculator()
        c.cycleSize()
        XCTAssertEqual(c.size, .w64)
        c.select(.hex); enter(&c, "8000000000000000")
        XCTAssertEqual(c.text(in: .dec), "−9,223,372,036,854,775,808")
        c.choose(.divide); enter(&c, "1"); c.negate(); c.equals()
        XCTAssertEqual(c.text(in: .hex), "8000 0000 0000 0000")
        c.choose(.mod); enter(&c, "1"); c.negate(); c.equals()
        XCTAssertEqual(c.text(in: .dec), "0")
        enter(&c, "1"); c.choose(.shiftLeft); enter(&c, "40"); c.equals()
        XCTAssertEqual(c.text(in: .dec), "0")
    }
}

final class UnitAndEquationTests: XCTestCase {
    private func convert(_ category: String, _ x: Double, _ a: String, _ b: String) -> Double? {
        let c = UnitCategory.all.first { $0.name == category }!
        return c.convert(x, from: c.units.firstIndex { $0.name.contains(a) }!, to: c.units.firstIndex { $0.name.contains(b) }!)
    }

    func testUnits() {
        XCTAssertEqual(convert("溫度", -40, "°C", "°F")!, -40, accuracy: 1e-9)
        XCTAssertEqual(convert("溫度", 100, "°C", "°F")!, 212, accuracy: 1e-9)
        XCTAssertNil(convert("溫度", -300, "°C", "K"))
        XCTAssertEqual(convert("溫度", -273.15, "°C", "K"), 0)
        XCTAssertEqual(convert("面積", 1, "坪", "m²")!, 3.305785, accuracy: 1e-6)
        XCTAssertEqual(convert("壓力", 1, "atm", "psi")!, 14.695949, accuracy: 1e-6)
        XCTAssertEqual(convert("功率", 1, "hp", "瓦 W")!, 745.699872, accuracy: 1e-6)
    }

    func testEquations() throws {
        XCTAssertEqual(try EquationKind.quadratic.solve(["1", "-5", "6"]), ["x₁ = 3", "x₂ = 2"])
        XCTAssertEqual(try EquationKind.quadratic.solve(["1", "2", "1"]), ["x = −1", "（含重根）"])
        XCTAssertEqual(try EquationKind.quadratic.solve(["1", "2", "5"]), ["x₁ = −1 + 2 i", "x₂ = −1 − 2 i"])
        XCTAssertEqual(try EquationKind.quadratic.solve(["3", "-4", "1"]), ["x₁ = 1", "x₂ = 0.3333333333（1/3）"])
        XCTAssertEqual(try EquationKind.cubic.solve(["1", "-6", "11", "-6"]), ["x₁ = 3", "x₂ = 2", "x₃ = 1"])
        XCTAssertEqual(try EquationKind.cubic.solve(["1", "-4", "5", "-2"]), ["x₁ = 2", "x₂ = 1", "（含重根）"])
        XCTAssertEqual(try EquationKind.cubic.solve(["1", "0", "1", "0"]), ["x₁ = 0", "x₂ = 1 i", "x₃ = −1 i"])
        XCTAssertEqual(try EquationKind.linear2.solve(EquationKind.linear2.example), ["x = 2", "y = 1"])
        XCTAssertEqual(try EquationKind.linear3.solve(EquationKind.linear3.example), ["x = 1", "y = 2", "z = 3"])
        XCTAssertEqual(try Equations.linear([[0, 1, 2], [1, 0, 3]]), [3, 2])
        XCTAssertThrowsError(try Equations.linear([[1, 1, 1], [2, 2, 2]])) { XCTAssertEqual(($0 as? CalcError)?.message, "有無限多組解") }
        XCTAssertThrowsError(try Equations.linear([[1, 1, 1], [2, 2, 3]])) { XCTAssertEqual(($0 as? CalcError)?.message, "無解") }
        XCTAssertThrowsError(try EquationKind.quadratic.solve(["0", "1", "1"]))
        XCTAssertThrowsError(try EquationKind.quadratic.solve(["", "1", "1"]))
    }
}
