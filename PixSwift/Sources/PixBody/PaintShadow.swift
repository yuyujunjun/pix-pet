// 影子：正下方的面接住自己那一段，出了边、出了前沿就落到下一层，不画到竖直的面上。离得越高越淡。只给数据，怎么画由调用方定。对应 engine.js 的 shadows、layers
import CoreGraphics
import Foundation
/// 一片影子：一个椭圆，墨色（#231f20），不透明度 alpha。clip 有值时只画落在里面的部分。坐标是画面里的世界坐标，y 向下
public struct Shadow: Equatable { public var x: Double, y: Double, rx: Double, ry: Double, alpha: Double, clip: CGRect? }
/// 除了猫自己还要画的。tucked：他整个在脚下那个面的前沿后头，那道前沿要画在他前面
public struct Layers { public var tucked: Bool, shadow: [Shadow] }

extension Plan {
    public func layers(_ p: Pose) -> Layers { let y = placeAt(p.t).deck.y - 6 - p.v.fl; return Layers(tucked: !(p.legs[0].foot.h < y || p.legs[1].foot.h < y || OVER.prefix(4).contains { p.v[$0] > 0.3 }), shadow: shadows(p)) }
    func shadows(_ p: Pose) -> [Shadow] { let held = steps[.LH].contains { $0.dangle != nil } ? 1 - clamp(p.off / 100) : 1 // 被提着：影子淡没，放下来再有
        return Shadow.cast(p, planes, max(0, airAt(p.t, true), airAt(p.t, false))).compactMap { var q = $0; q.alpha *= held; return q.alpha > 0.001 ? q : nil } }
}
extension Shadow { public static let ink = CGColor(srgbRed: 35 / 255, green: 31 / 255, blue: 32 / 255, alpha: 1)
    private static let DEEP = 95.0 // 台面纵深的一半
    static func cast(_ p: Pose, _ planes: [Deck], _ air: Double) -> [Shadow] {
        let v = p.v, up = v.fl + air, x = lerp((p.chest[0] + p.pelv[0]) / 2, p.rf.x + p.rf.m * 10, v.w), z = v.z - 62 * clamp(v.flop); var out: [Shadow] = [], open = [(a: -1e6, b: 1e6, zf: -1e6)] // open：还没被挡住的 [左, 右, 纵深至少多靠前]
        for q in planes.filter({ $0.y <= up + 1 || air > 1 }).sorted(by: { $0.y > $1.y }) {
            let gap = up - q.y, sx = lerp(235, 330, abs(cos(v.yawP))) * (1 - min(gap, 420) / 700), rx = sx + v.w * 20 - 50 * v.sit, alpha = 0.15 * (1 - gap / 420), ry = sx * 0.13 + 8, y = G + K * z + 2 - q.y, edge = q.x1 - q.x0 < 1e5 ? q.z + DEEP : 1e6; if alpha <= 0 { break }
            func line(_ z: Double) -> Double { G + K * z - q.y }
            if gap >= -1 { for o in open { let lo = max(o.a, q.x0), hi = min(o.b, q.x1), top = max(y - ry, line(o.zf)), bot = min(y + ry, line(edge)); if hi <= x - rx || lo >= x + rx || top >= bot { continue }
                let cut = lo > x - rx || hi < x + rx || top > y - ry || bot < y + ry, l = max(lo, x - 900); out.append(Shadow(x: x, y: y, rx: rx, ry: ry, alpha: alpha, clip: cut ? CGRect(x: l, y: top, width: min(hi, x + 900) - l, height: bot - top) : nil)) } }
            open = open.flatMap { o in [(a: o.a, b: min(o.b, q.x0), zf: o.zf), (a: max(o.a, q.x0), b: min(o.b, q.x1), zf: max(o.zf, edge)), (a: max(o.a, q.x1), b: o.b, zf: o.zf)].filter { $0.b > $0.a && $0.zf < 1e6 } } }
        return out }
}

/// 点到他哪儿了
public enum Struck { case head, body }
extension Pose {
    /// 猫在不在这块画面里：不在就不用 build 和 draw
    public func seen(_ view: CGRect) -> Bool { v.x > view.minX - 700 && v.x < view.maxX + 700 }
    /// (X, Y) 是画面里的世界坐标，y 向下，不用管他站得多高。没点到猫是 nil
    public func hit(_ X: Double, _ Y0: Double) -> Struck? {
        let Y = Y0 + v.fl; func near(_ q: P3, _ r: Double) -> Bool { (sq(q[0] - X) + sq(G + K * q[1] - q[2] - Y)).squareRoot() < r }
        if v.w > 0.5 { let u = rf.m * (X - rf.x) + 480, y = Y - K * (rf.z - 26), h = Rest3.head(v.h, 0); return (sq(u - h[0]) + sq(y - h[1])).squareRoot() < 215 ? .head : u > 50 && u < 890 && y > 270 && y < 730 ? .body : nil }
        if near(head, 215) { return .head }; return near(chest, 175) || near(mid, 175) || near(pelv, 180) || (abs(X - v.x) < 260 && Y > G + K * mid[1] - mid[2] && Y < G + 60) ? .body : nil }
}
