/// 物理常數，數值採 CODATA 2022。
public struct PhysicalConstant: Identifiable, Hashable, Sendable {
    public let id, symbol, name: String
    public let value: Double
    public let unit: String

    public static let all: [PhysicalConstant] = [
        .init(id: "c", symbol: "c", name: "光速", value: 299_792_458, unit: "m/s"),
        .init(id: "g", symbol: "g", name: "標準重力加速度", value: 9.80665, unit: "m/s²"),
        .init(id: "G", symbol: "G", name: "萬有引力常數", value: 6.67430e-11, unit: "N·m²/kg²"),
        .init(id: "h", symbol: "h", name: "普朗克常數", value: 6.62607015e-34, unit: "J·s"),
        .init(id: "kB", symbol: "k", name: "波茲曼常數", value: 1.380649e-23, unit: "J/K"),
        .init(id: "NA", symbol: "Nᴀ", name: "亞佛加厥常數", value: 6.02214076e23, unit: "1/mol"),
        .init(id: "R", symbol: "R", name: "理想氣體常數", value: 8.314462618, unit: "J/(mol·K)"),
        .init(id: "qe", symbol: "qₑ", name: "基本電荷", value: 1.602176634e-19, unit: "C"),
        .init(id: "me", symbol: "mₑ", name: "電子質量", value: 9.1093837139e-31, unit: "kg"),
        .init(id: "mp", symbol: "mₚ", name: "質子質量", value: 1.67262192595e-27, unit: "kg"),
        .init(id: "e0", symbol: "ε₀", name: "真空電容率", value: 8.8541878188e-12, unit: "F/m"),
        .init(id: "u0", symbol: "μ₀", name: "真空磁導率", value: 1.25663706127e-6, unit: "N/A²"),
        .init(id: "sb", symbol: "σ", name: "史特凡－波茲曼常數", value: 5.670374419e-8, unit: "W/(m²·K⁴)"),
    ]
    static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}
