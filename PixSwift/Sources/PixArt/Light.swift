import Foundation

func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
func ease(_ u: Double) -> Double { let u = clamp(u); return u * u * (3 - 2 * u) }
func mod(_ a: Double, _ n: Double) -> Double { let r = a.truncatingRemainder(dividingBy: n); return r < 0 ? r + n : r }

/// 一天里的光，按钟点连续变
public struct Light {
    let h: Double, amb: RGB, top: RGB, low: RGB, far: RGB, near: RGB, sun: Double, star: Double, lamp: Double
    struct Key { let h: Double, amb: RGB, sky: [RGB], sun, star, lamp: Double }
    static func k(_ h: Double, _ a: (Double, Double, Double), _ sky: String, _ s: Double, _ st: Double, _ l: Double) -> Key { Key(h: h, amb: RGB(a.0, a.1, a.2), sky: sky.split(separator: " ").map { hex(String($0)) }, sun: s, star: st, lamp: l) }
    // 钟点，环境光，天顶 天边 远山 近树，日光斑，星，灯
    static let day = [
        k(0, (0.60, 0.57, 0.77), "#434c78 #7f87ae #69739b #59638a", 0, 1, 0), k(4.8, (0.60, 0.57, 0.77), "#434c78 #7f87ae #69739b #59638a", 0, 1, 0),
        k(6.3, (0.95, 0.87, 0.88), "#b3bcda #f7d3bf #c3bccb #a7b3a9", 0.25, 0, 0), k(8, (1, 0.97, 0.94), "#b4d8e6 #f6ecd6 #bfd5c6 #a3c09a", 0.75, 0, 0),
        k(12, (1, 1, 1), "#acd7e9 #e6f1ea #bcd6c6 #9fc094", 0.6, 0, 0), k(16, (1, 0.98, 0.94), "#b0d3e2 #f3ecd6 #bdd3c2 #a2bd93", 0.75, 0, 0),
        k(18, (1, 0.89, 0.80), "#cda6bb #fbc79d #bb9ca6 #988f82", 0.5, 0, 0.4), k(19.4, (0.80, 0.71, 0.77), "#6a6799 #cf9fae #8a7fa3 #6f6b8b", 0, 0.3, 1),
        k(20.8, (0.68, 0.61, 0.76), "#434c78 #7f87ae #69739b #59638a", 0, 1, 1), k(23.2, (0.68, 0.61, 0.76), "#434c78 #7f87ae #69739b #59638a", 0, 1, 1),
        k(23.8, (0.60, 0.57, 0.77), "#434c78 #7f87ae #69739b #59638a", 0, 1, 0), k(24, (0.60, 0.57, 0.77), "#434c78 #7f87ae #69739b #59638a", 0, 1, 0)]
    public init(hour: Double) {
        h = (mod(hour, 24) * 20).rounded() / 20; let now = h // 每 3 分钟一档，不动的画面才存得住
        let i = max(0, min(Self.day.count - 2, Self.day.lastIndex { $0.h <= now } ?? 0)), a = Self.day[i], b = Self.day[i + 1], u = ease((h - a.h) / (b.h - a.h))
        amb = mix(a.amb, b.amb, u); let s = zip(a.sky, b.sky).map { mix($0, $1, u) }; top = s[0]; low = s[1]; far = s[2]; near = s[3]
        sun = lerp(a.sun, b.sun, u) * 0.975; star = lerp(a.star, b.star, u) * 0.7875; lamp = lerp(a.lamp, b.lamp, u) // 晴天有几朵云的亮度
    }
    /// 物体的颜色都过这一道光
    func c(_ q: RGB, _ k: Double = 1) -> RGB { q * (RGB(1, 1, 1) + (amb - RGB(1, 1, 1)) * k) }
    func c(_ s: String, _ k: Double = 1) -> RGB { c(hex(s), k) }
    /// 猫会碰到的东西少压暗一点，夜里不发脏
    func p(_ q: RGB) -> RGB { c(q, 0.75) }
    /// 绿色遇上紫色夜光会变死灰，补一点青
    func bed(_ s: String) -> RGB { mix(p(hex(s)), RGB(112, 152, 146), 0.34 * star) }
}
