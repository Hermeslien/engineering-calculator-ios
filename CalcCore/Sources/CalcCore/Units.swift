import Foundation

/// 換算為基準單位：base = x × factor + offset。
public struct UnitDef: Hashable, Sendable {
    public let name: String
    let factor, offset: Double
    init(_ name: String, _ factor: Double, offset: Double = 0) {
        self.name = name; self.factor = factor; self.offset = offset
    }
}

public struct UnitCategory: Identifiable, Hashable, Sendable {
    public let name: String
    public let units: [UnitDef]
    public var id: String { name }

    /// 低於絕對零度時傳回 nil。
    public func convert(_ x: Double, from a: Int, to b: Int) -> Double? {
        let (s, t) = (units[a], units[b])
        if name == "溫度", Numerics.add(x * s.factor, s.offset) < 0 { return nil }
        if a == b { return x }
        if s.offset == 0, t.offset == 0 { return x * s.factor / t.factor }
        return Numerics.add(x * s.factor + s.offset, -t.offset) / t.factor
    }

    private static let lb = 0.45359237, ft = 0.3048, g0 = 9.80665, btu = 1055.05585262
    private static let ping = 400.0 / 121

    public static let all: [UnitCategory] = [
        .init(name: "長度", units: [.init("公尺 m", 1), .init("公分 cm", 0.01), .init("公釐 mm", 0.001), .init("微米 μm", 1e-6), .init("奈米 nm", 1e-9), .init("公里 km", 1e3), .init("英寸 in", 0.0254), .init("英尺 ft", ft), .init("碼 yd", 0.9144), .init("英里 mi", 1609.344), .init("海里 nmi", 1852)]),
        .init(name: "面積", units: [.init("平方公尺 m²", 1), .init("坪", ping), .init("平方公分 cm²", 1e-4), .init("平方公里 km²", 1e6), .init("公頃 ha", 1e4), .init("甲", 2934 * ping), .init("平方英尺 ft²", ft * ft), .init("英畝 acre", 4046.8564224)]),
        .init(name: "體積", units: [.init("公升 L", 1), .init("毫升 mL", 0.001), .init("立方公尺 m³", 1e3), .init("立方英寸 in³", 0.016387064), .init("立方英尺 ft³", 28.316846592), .init("美制加侖 gal", 3.785411784), .init("美制液盎司 fl oz", 0.0295735295625)]),
        .init(name: "質量", units: [.init("公斤 kg", 1), .init("公克 g", 0.001), .init("毫克 mg", 1e-6), .init("公噸 t", 1e3), .init("台斤", 0.6), .init("台兩", 0.0375), .init("磅 lb", lb), .init("盎司 oz", lb / 16)]),
        .init(name: "溫度", units: [.init("攝氏 °C", 1, offset: 273.15), .init("華氏 °F", 5.0 / 9, offset: 459.67 * 5 / 9), .init("克氏 K", 1)]),
        .init(name: "壓力", units: [.init("千帕 kPa", 1e3), .init("帕 Pa", 1), .init("百萬帕 MPa", 1e6), .init("巴 bar", 1e5), .init("大氣壓 atm", 101_325), .init("kgf/cm²", 98_066.5), .init("psi", lb * g0 / (0.0254 * 0.0254)), .init("毫米汞柱 mmHg", 133.322387415)]),
        .init(name: "力", units: [.init("牛頓 N", 1), .init("千牛頓 kN", 1e3), .init("公斤力 kgf", g0), .init("公噸力 tf", g0 * 1e3), .init("磅力 lbf", lb * g0)]),
        .init(name: "力矩", units: [.init("N·m", 1), .init("kN·m", 1e3), .init("kgf·m", g0), .init("kgf·cm", g0 / 100), .init("lbf·ft", lb * g0 * ft), .init("lbf·in", lb * g0 * 0.0254)]),
        .init(name: "能量", units: [.init("焦耳 J", 1), .init("千焦 kJ", 1e3), .init("卡 cal", 4.184), .init("大卡 kcal", 4184), .init("瓦時 Wh", 3600), .init("度 kWh", 3.6e6), .init("BTU", btu), .init("電子伏特 eV", 1.602176634e-19)]),
        .init(name: "功率", units: [.init("瓦 W", 1), .init("千瓦 kW", 1e3), .init("公制馬力 PS", 75 * g0), .init("英制馬力 hp", 550 * lb * g0 * ft), .init("BTU/h", btu / 3600), .init("美制冷凍噸 RT", 12_000 * btu / 3600)]),
        .init(name: "速度", units: [.init("公尺/秒 m/s", 1), .init("公里/時 km/h", 1 / 3.6), .init("英里/時 mph", 0.44704), .init("節 kn", 1852.0 / 3600), .init("英尺/秒 ft/s", ft)]),
        .init(name: "角度", units: [.init("度 °", .pi / 180), .init("弧度 rad", 1), .init("梯度 gon", .pi / 200), .init("角分 ′", .pi / 10_800), .init("角秒 ″", .pi / 648_000), .init("圈 rev", 2 * .pi)]),
        .init(name: "資料量", units: [.init("位元組 B", 1), .init("位元 bit", 0.125), .init("KB", 1e3), .init("MB", 1e6), .init("GB", 1e9), .init("TB", 1e12), .init("KiB", 1024), .init("MiB", 1_048_576), .init("GiB", 1_073_741_824), .init("TiB", 1_099_511_627_776)]),
    ]
}

/// 解析輸入欄位：接受逗號分組、分數（1/3）與科學記號。
public func parseNumber(_ text: String) -> Double? {
    let s = text.replacingOccurrences(of: "−", with: "-").filter { $0 != "," && !$0.isWhitespace }
    guard s.allSatisfy({ "0123456789.+-eE/".contains($0) }) else { return nil }
    let parts = s.split(separator: "/", omittingEmptySubsequences: false).map { Double($0) }
    guard parts.count <= 2, let a = parts[0] else { return nil }
    guard parts.count == 2 else { return a.isFinite ? a : nil }
    guard let b = parts[1], b != 0, (a / b).isFinite else { return nil }
    return a / b
}
