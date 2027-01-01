// 花纹只有这一份：身上、腿上哪里黑哪里白。站、坐、趴、翻身都从这里取色，换花纹只改这一个文件。脸上的面罩在 PaintHead.swift，尾巴整条黑
// 左右指猫自己的左右，两边不一样
import Foundation

public enum Coat {
    /// 用不用照真猫改的新花纹。定下来以后把下面“旧花纹”整段和用到它的两处一起删掉
    public static var real = true

    /// 一侧身子的黑块。横轴沿脊柱朝尾（约 -230 是肩，60 是胯），纵轴从脊柱往下（约 -130 是背，190 是肚子）；这几个点抹圆以后就是边界
    private static let left = Map([P2(-116, -520), P2(-108, -120), P2(-92, -40), P2(-98, 20), P2(-98, 72), P2(-62, 94), P2(-12, 62), P2(44, 54), P2(74, 124), P2(56, 300), P2(520, 300), P2(520, -520)])
    private static let right = Map([P2(-116, -520), P2(-108, -120), P2(-94, -40), P2(-98, 40), P2(-100, 118), P2(-66, 156), P2(0, 150), P2(60, 156), P2(56, 300), P2(520, 300), P2(520, -520)])
    /// 右后腿：[沿腿几成, 从腿的正中往后多少起是黑的]（-1 最前，1 最后）。大腿前面那块白和肚子连着，黑的沿腿后缘到小腿收住。左后腿、两条前腿全白
    private static let hind: [P2] = [P2(0, 0.2), P2(0.35, 0.12), P2(0.6, 0.3), P2(0.74, 0.62), P2(0.84, 1.4)]
    /// 趴着的轮廓画在另一张纸上：挪这么多就是上面的坐标
    private static let paper = P2(634, 408)

    /// 离黑白分界多远，里面为正
    static func body(_ isLeft: Bool, _ x: Double, _ y: Double) -> Double { real ? (isLeft ? left : right).at(x, y) : Saddle.at(x, y) }
    static func lain(_ isLeft: Bool, _ x: Double, _ y: Double) -> Double { (isLeft ? left : right).at(x - paper[0], y - paper[1]) }
    static func leg(_ u: Double, _ back: Double) -> Double {
        let i = hind.firstIndex { $0[0] >= u } ?? hind.count, a = hind[max(0, i - 1)], b = hind[min(hind.count - 1, i)], k = b[0] > a[0] ? (u - a[0]) / (b[0] - a[0]) : 0
        return 50 * (back - a[1] - (b[1] - a[1]) * clamp(k)) }

    /// 形状固定，距离预先算成表再插值
    private final class Map {
        private let line: [P2], grid: [Float]
        private static let X = -440.0, Y = -230.0, S = 3.0, W = 260, H = 190
        init(_ q: [P2]) {
            var p = q; for _ in 0..<3 { p = p.indices.flatMap { i in let a = p[i], b = p[(i + 1) % p.count]; return [a * 0.75 + b * 0.25, a * 0.25 + b * 0.75] } }
            line = p; grid = (0..<Map.W * Map.H).map { Float(Map.exact(p, Map.X + Double($0 % Map.W) * Map.S, Map.Y + Double($0 / Map.W) * Map.S)) } }
        private static func exact(_ L: [P2], _ x: Double, _ y: Double) -> Double { var d = 1e9, inside = false, b = L[L.count - 1]
            for a in L { let e = b - a, u = clamp(((x - a[0]) * e[0] + (y - a[1]) * e[1]) / (e * e).sum()), q = P2(x, y) - a - e * u; d = min(d, (q * q).sum().squareRoot()); if (a[1] > y) != (b[1] > y) && x < e[0] * (y - a[1]) / e[1] + a[0] { inside.toggle() }; b = a }
            return inside ? d : -d }
        func at(_ x: Double, _ y: Double) -> Double {
            let u = (x - Map.X) / Map.S, v = (y - Map.Y) / Map.S, W = Map.W; if !(u >= 0 && v >= 0 && u < Double(W - 1) && v < Double(Map.H - 1)) { return Map.exact(line, x, y) }
            return grid.withUnsafeBufferPointer { g in let i = Int(u), j = Int(v), a = u - Double(i), b = v - Double(j), o = j * W + i, p = Double(g[o]) + (Double(g[o + 1]) - Double(g[o])) * a, q = Double(g[o + W]) + (Double(g[o + W + 1]) - Double(g[o + W])) * a; return p + (q - p) * b } }
    }
}

// MARK: 旧花纹：左右一样，站着一份、趴着一份
/// 鞍斑边界：横轴沿脊柱朝尾，纵轴离脊柱向下。形状固定，距离预先算成表再插值
private enum Saddle {
    private static let LINE: [P2] = { var p = [P2(-70, -520), P2(-76, -110), P2(-88, -40), P2(-98, 20), P2(-98, 76), P2(-60, 88), P2(-10, 58), P2(50, 52), P2(120, 120), P2(300, 260), P2(520, 0), P2(500, -520)]
        for _ in 0..<3 { p = p.indices.flatMap { i in let a = p[i], b = p[(i + 1) % p.count]; return [a * 0.75 + b * 0.25, a * 0.25 + b * 0.75] } }; return p }()
    private static func exact(_ x: Double, _ y: Double) -> Double { var d = 1e9, inside = false, b = LINE[LINE.count - 1]
        for a in LINE { let e = b - a, u = clamp(((x - a[0]) * e[0] + (y - a[1]) * e[1]) / (e * e).sum()), q = P2(x, y) - a - e * u; d = min(d, (q * q).sum().squareRoot()); if (a[1] > y) != (b[1] > y) && x < e[0] * (y - a[1]) / e[1] + a[0] { inside.toggle() }; b = a }
        return inside ? d : -d }
    private static let X = -440.0, Y = -230.0, S = 3.0, W = 260, H = 170
    private static let grid: UnsafeMutablePointer<Float> = { let g = UnsafeMutablePointer<Float>.allocate(capacity: W * H); for j in 0..<H { for i in 0..<W { g[j * W + i] = Float(exact(X + Double(i) * S, Y + Double(j) * S)) } }; return g }()
    /// 离黑白分界多远，里面为正
    static func at(_ x: Double, _ y: Double) -> Double {
        let u = (x - X) / S, v = (y - Y) / S; if !(u >= 0 && v >= 0 && u < Double(W - 1) && v < Double(H - 1)) { return exact(x, y) }
        let i = Int(u), j = Int(v), a = u - Double(i), b = v - Double(j), o = grid + (j * W + i), p = Double(o[0]) + (Double(o[1]) - Double(o[0])) * a, q = Double(o[W]) + (Double(o[W + 1]) - Double(o[W])) * a; return p + (q - p) * b }
}
/// 点到多边形边界的有符号距离，里面为正。边分成小段，离得远的整段跳过，结果和逐边算完全一样
struct Outline {
    var E: [(a: P2, e: P2, l: Double)], C: [(s: Int, e: Int, x0: Double, x1: Double, y0: Double, y1: Double)] = [], c = 0, x = 1e9, y = 0.0, d = 0.0
    init(_ p: Curve) { let n = p.count; E = (0..<n).map { let a = p[$0], e = p[($0 + n - 1) % n] - a; return (a, e, (e * e).sum()) }
        for s in stride(from: 0, to: n, by: 8) { var q = (s: s, e: min(n, s + 8), x0: 1e9, x1: -1e9, y0: 1e9, y1: -1e9); for i in s..<q.e { let a = E[i].a, b = a + E[i].e; q.x0 = min(q.x0, a[0], b[0]); q.x1 = max(q.x1, a[0], b[0]); q.y0 = min(q.y0, a[1], b[1]); q.y1 = max(q.y1, a[1], b[1]) }; C.append(q) } }
    mutating func exact(_ x: Double, _ y: Double) -> Double { let c0 = c; var d = 1e18, inside = false
        E.withUnsafeBufferPointer { E in C.withUnsafeBufferPointer { C in for i in -1..<C.count { if i == c0 { continue }; let k = i < 0 ? c0 : i /* 先看上回最近的那一段，后面的多半整段跳过 */, q = C[k]
            let dx = x < q.x0 ? q.x0 - x : x > q.x1 ? x - q.x1 : 0, dy = y < q.y0 ? q.y0 - y : y > q.y1 ? y - q.y1 : 0, near = dx * dx + dy * dy < d; if !near && !(dy == 0 && x < q.x1) { continue }
            for o in q.s..<q.e { let (a, e, l) = E[o], px = x - a[0], py = y - a[1]; if near { let u = l != 0 ? clamp((px * e[0] + py * e[1]) / l) : 0, qx = px - e[0] * u, qy = py - e[1] * u, r = qx * qx + qy * qy; if r < d { d = r; c = k } }
                if (a[1] > y) != (a[1] + e[1] > y) && x < e[0] * (y - a[1]) / e[1] + a[0] { inside.toggle() } } } } }
        d = d.squareRoot(); return inside ? d : -d }
    /// 距离每走一步最多变一步那么多。离边界还远的点沿用上一点的下限，只有靠近边界的才精算，画出来的边界一样
    mutating func rough(_ X: Double, _ Y: Double) -> Double { let a = abs(d) - ((X - x) * (X - x) + (Y - y) * (Y - y)).squareRoot(); d = a > 36 ? (d > 0 ? a : -a) : exact(X, Y); x = X; y = Y; return d }
}

extension Rest3 {
    private static let RAYS: Curve = (0..<120).map { let a = 2 * PI * Double($0) / 120; return P2(cos(a), sin(a)) }
    /// 从 c 发射线取轮廓。每条边只管它张开的那几条射线
    private static func radial(_ p: Curve, _ c: P2) -> Curve {
        let n = RAYS.count, unit = Double(n) / (2 * PI); var best = [Double](repeating: 0, count: n), a = p[p.count - 1] - c, ta = atan2(a[1], a[0]) * unit
        for q in p { let b = q - c, tb = atan2(b[1], b[0]) * unit, e = b - a; var w = tb - ta; if w > Double(n) / 2 { w -= Double(n) } else if w < -Double(n) / 2 { w += Double(n) }; let lo = min(ta, ta + w), hi = max(ta, ta + w), i0 = Int((lo - 1e-4).rounded(.up)), i1 = Int((hi + 1e-4).rounded(.down))
            if i0 <= i1 { for i in i0...i1 { let k = (i + 2 * n) % n, d = RAYS[k], den = d[0] * e[1] - d[1] * e[0], s = a[0] * d[1] - a[1] * d[0], u = den > 0 ? s : -s, l = abs(den); if l < 1e-9 || u < -1e-6 * l || u > (1 + 1e-6) * l { continue }; best[k] = max(best[k], (a[0] * e[1] - a[1] * e[0]) / den) } }
            a = b; ta = tb }
        return (0..<n).map { c + RAYS[$0] * best[$0] } }
    private static func smooth(_ p: Curve, _ k: Int) -> Curve { var p = p; let n = p.count; for _ in 0..<k { let q = p; for i in 0..<n { p[i] = (q[(i + n - 1) % n] + q[i] * 2 + q[(i + 1) % n]) / 4 } }; return p }
    private static let SC = P2(650, 390)
    private static let SR: [Double] = { let p = [P2(-84, -420), P2(-96, -170), P2(-112, -80), P2(-114, 0), P2(-106, 62), P2(-78, 96), P2(-34, 106), P2(-30, 150), P2(-60, 330), P2(420, 420), P2(420, -420)]; return radial(smooth(Curve(even(p + [p[0]], 181)[..<180]), 60), P2(0, 0)).map(hyp) }()
    /// 鞍斑：躯干轮廓里面的一块，只决定哪里黑哪里白
    static func saddle(_ h: Double, _ b: Double) -> Curve {
        var c = Curve(); c.reserveCapacity(81); let k = P2(766, 366); seg(&c, P2(279, 500), P2(277, 243 - 25 * h - 7 * b), P2(650, 182 - 7 * b), k, 40); seg(&c, k, P2(892, 552), P2(741, 656), P2(633, 650), 40); c.append(P2(306, 646))
        let p = radial(radial(c, P2(540, 450)), SC); return smooth(p.indices.map { let l = hyp(p[$0] - SC); return L2(SC, p[$0], min(1, SR[$0] / (l == 0 ? 1 : l))) }, 2) }
}
