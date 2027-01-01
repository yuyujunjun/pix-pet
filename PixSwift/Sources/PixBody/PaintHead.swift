// 立体的头：认可的那张脸原样画进一张贴图，再贴到头的曲面上。没有第二张脸，不换图，不淡入。对应 head.js 和 engine.js 的 headSvg
// 坐标：x 向右、y 向下、z 朝观众，原点是头的中心
import CoreGraphics
import Foundation

/// 脸上要画什么，摊平成一串数：先是笔画，再是怎么上色。两张脸的数一样就不用重画
struct FaceArt: Equatable {
    enum Op { static let move = 1.0, line = 2.0, quad = 3.0, cubic = 4.0, close = 5.0, paint = 6.0, oval = 7.0, push = 8.0, pop = 9.0 }
    /// 颜色号
    enum Ink: Int { case none, ink, milk, eye, pink, lip, tongue, groove }
    /// c 全部；从 eyes 起是眼睛、鼻子、嘴，前面是面罩；rim 是脸的外轮廓（一段起点加两条三次曲线）
    var c: [Double] = [], eyes = 0, rim: [P2] = [], jaw = 0.0
    private mutating func M(_ x: Double, _ y: Double) { c += [Op.move, x, y] }
    private mutating func L(_ x: Double, _ y: Double) { c += [Op.line, x, y] }
    private mutating func Q(_ a: Double, _ b: Double, _ x: Double, _ y: Double) { c += [Op.quad, a, b, x, y] }
    private mutating func C(_ a: P2, _ b: P2, _ d: P2) { c += [Op.cubic, a[0], a[1], b[0], b[1], d[0], d[1]] }
    private mutating func paint(_ fill: Ink, _ width: Double = 0, _ stroke: Ink = .ink, alpha: Double = 1) { c += [Op.paint, Double(fill.rawValue), width, Double(stroke.rawValue), alpha] }
    private mutating func shut() { c.append(Op.close) }
    private mutating func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ k: Ink) { c += [Op.oval, f1(x), f1(y), rx, ry, Double(k.rawValue)] }

    /// 照这一刻的神情重写。数都留一位小数，和原画一样；所以差得很小的两刻是同一张脸
    mutating func write(_ p: Pose) {
        let q = p.q, a = (1 + q) / 2, S = jsRound(p.face) /* 脸在头上左右挪，一个单位不到半个像素；取整了，头微微动时底子不用重画 */, v = p.v; c.removeAll(keepingCapacity: true); jaw = 16 * clamp(v.yawn)
        func pr(_ r: P2, _ l: P2) -> P2 { P2(a * r[0] - (1 - a) * l[0], a * r[1] + (1 - a) * l[1]) }; func pl(_ r: P2, _ l: P2) -> P2 { P2(a * l[0] - (1 - a) * r[0], a * l[1] + (1 - a) * r[1]) }; func s(_ p: P2, _ d: Double = 0) -> P2 { P2(f1(p[0] + d), f1(p[1])) }
        func r(_ i: Int) -> P2 { pr(FaceArt.R[i], FaceArt.F[i]) }; func l(_ i: Int) -> P2 { pl(FaceArt.R[i], FaceArt.F[i]) }; func br(_ i: Int) -> P2 { s(pr(FaceArt.BR[i], FaceArt.BL[i]), S) }; func bl(_ i: Int) -> P2 { s(pl(FaceArt.BR[i], FaceArt.BL[i]), S) }
        let l0 = s(l(0)), r0 = s(r(0)), t1 = s(pl(P2(166, -213), P2(-188, -201))), t2 = s(pr(P2(166, -213), P2(-188, -201)))
        rim.removeAll(keepingCapacity: true); rim += [l0, t1, t2, r0, s(pr(P2(224, 189), P2(-222, 191))), s(pl(P2(224, 189), P2(-222, 191)))]
        // 面罩：白尖只略高过眼睛，两眼间收窄，眼下向两侧展开成口鼻
        func Q2(_ a: P2, _ b: P2) { Q(a[0], a[1], b[0], b[1]) }; let r1 = s(r(1)), r2 = s(r(2)), r3 = s(r(3), S * 0.6)
        M(l0[0], l0[1]); C(t1, t2, r0); Q2(r1, r2); Q2(r3, br(0)); Q2(br(1), br(2)); Q2(br(3), P2(f1(-9 * q + S), -84)); Q2(bl(3), bl(2)); Q2(bl(1), bl(0)); Q2(s(l(3), S * 0.6), s(l(2))); Q2(s(l(1)), l0); shut(); paint(.ink); eyes = c.count

        let blink = p.blink, z0 = p.sleepy, drowse = z0 > 0 && blink > 0.4, lids = blink < 0.6 ? 1 - 0.96 * blink : 0.424 * clamp((0.95 - blink) / 0.35), open = drowse ? max(0.84 * z0, lids) : lids, closed = clamp((blink - 0.68) / 0.27) * (1 - clamp(z0 / 0.3)) // 眼皮连续地合上：再往下眼缝收到零，闭眼那道线同时从细变粗
        for j in [-1.0, 1.0] { let ex = f1(j * 83 - 7 * q + S); c += [Op.push, ex, -12, (open * 1000).rounded() / 1000]
            if open > 0.004 { oval(0, 0, 42, 44, .eye); let k = v.pup, st = v.still, e = 1 - sq(max(0, k)), X = p.gaze[0] * e, Y = p.gaze[1] * e, w = 10 + (k > 0 ? 3 : 2.5) * k; oval(X, Y, f1(lerp(31 + (k > 0 ? 4 : 16) * k, 25 + 10 * k, st)), f1(lerp(34 + 4 * max(0, k), 35 + 3 * k, st)), .ink); oval(X - 10 * q, Y - 15, f1(w), f1(w), .milk) }
            if drowse && open > 0.004 { M(-46, -2); Q(0, -13, 46, -2); L(46, -50); L(-46, -50); shut(); paint(.ink); M(-41, -3); Q(0, -13, 41, -3); paint(.none, 6, .milk) } // 沉下来的上眼皮，盖住上半只眼
            if open > 0.1 { lid(v, j) }; c.append(Op.pop)
            if closed > 0.02 { let z = ease((v.happy - 0.15) / 0.7), x = f1(-35 - z), y = f1(-3 + 17 * z); c += [Op.push, ex, -12, 1]; M(x, y); Q(x + f1(35 + z), y + f1(lerp(27 * closed, -42, z)), x + f1(70 + 2 * z), y); paint(.none, f1((9 + 2 * z) * closed), .milk); c.append(Op.pop) } } // 闭眼的弧和笑眼的弧连着变，不换图
        let N = -7 * q + S * 1.15 + p.rep.nose * 5; func n(_ x: Double) -> Double { f1(N + (x + 7)) }
        M(n(-26), 43); Q(n(-26), 32, n(-7), 36); Q(n(10), 33, n(11), 44); Q(n(7), 55, n(-6), 60); Q(n(-21), 55, n(-26), 43); shut(); paint(.pink, 4)
        let u = 13 * v.smile, w = clamp(v.yawn / 0.12), cx = abs(u) * 0.35 - 13 * w, cy = f1(82 - u - 11 * w) // 嘴一张开，嘴角线就收进嘴里
        M(n(-6), 59); Q(n(-8), 76, n(-32 - cx), cy); M(n(-6), 59); Q(n(-5), 76, n(15 + cx), cy); paint(.none, 5); mouth(v, N, p.rep.m) }

    /// 上眼皮：眼周本来就是黑毛，用黑色从上往下压，不改眼睛本身。mad 内低外高，sad 外低内高，squint 平着压
    private mutating func lid(_ v: V, _ j: Double) {
        let k = max(v.mad, v.squint, 0.72 * v.sad); if k < 0.03 { return }; let y = lerp(-50, -6, clamp(k)), s = 17 * (clamp(v.mad) - 1.15 * clamp(v.sad)) * j
        M(-48, f1(y + s)); L(48, f1(y - s)); L(48, -54); L(-48, -54); shut(); paint(.ink); if k > 0.5 { M(-40, f1(y + s * 0.83)); L(40, f1(y - s * 0.83)); paint(.none, 5, .milk, alpha: f1(clamp(k * 2 - 1))) } }
    private mutating func mouth(_ v: V, _ N: Double, _ m: Double) {
        let y = clamp(v.yawn), l = clamp(v.tongue, 0, 1.9), up = clamp(v.lap), go = 40 * clamp(-v.lap) * -m // 往前伸着舔
        func tongue(_ A: inout FaceArt) { if l <= 0.02 { return }; let h = 14 * min(1, l * 5) + 34 * l, tip = lerp(78 + h, 66 - h * 0.55, up), e = lerp(74 + h, 84 - h * 0.5, up), w = lerp(21, 25, up) * (up > 0.5 ? 1 : -1), r = up > 0.5 ? -17.0 : 17
            A.M(f1(N - 17), 76); if up > 0.5 { A.Q(f1(N), f1(88 + 8 * up), f1(N + 17), 76) }; A.Q(f1(N + w), f1(e), f1(N + go), f1(tip)); A.Q(f1(N - w), f1(e), f1(N + r), 76); A.shut(); A.paint(.tongue, 5); A.M(f1(N), 80); A.L(f1(N + go * 0.7), f1(max(80, tip + lerp(-12, 12, up)))); A.paint(.none, 3, .groove) }
        if up <= 0.5 { tongue(&self) }
        if y > 0.03 { let H = 82 * y, z = clamp(v.sneer), W = 20 + 42 * y + 12 * z, b = 66.0, a = b - 13 * z // 上唇两边掀到哪
            M(f1(N - W * 0.7), a); Q(f1(N), f1(b - 6 + 22 * z), f1(N + W * 0.7), a); Q(f1(N + W * 1.25), f1(a + H * 0.9), f1(N), f1(a + H)); Q(f1(N - W * 1.25), f1(a + H * 0.9), f1(N - W * 0.7), a); shut(); paint(.lip, 6)
            if y > 0.3 { M(f1(N - W * 0.5), f1(a + H * 0.8)); Q(f1(N), f1(a + H * 0.32), f1(N + W * 0.5), f1(a + H * 0.8)); Q(f1(N), f1(a + H * 1.02), f1(N - W * 0.5), f1(a + H * 0.8)); shut(); paint(.tongue)
                for j in [-1.0, 1.0] { let x = f1(N + j * W * 0.5 - 6), y1 = a + f1(17 * y + 9 * z); M(x, a); L(x + 6, y1); L(x + 12, y1 + f1(-17 * y - 9 * z)); shut(); paint(.milk) } } }
        if up > 0.5 { tongue(&self) } } // 往上卷时盖在嘴唇和鼻尖前面
    private static let R = [P2(195, -16), P2(199, 24), P2(190, 49), P2(108, 86), P2(34, 25)], F = [P2(-195, -12), P2(-196, 28), P2(-186, 44), P2(-128, 73), P2(-34, 24)]
    private static let BR = [P2(56, 50), P2(28, 28), P2(23, -14), P2(13, -54)], BL = [P2(-66, 46), P2(-42, 28), P2(-37, -14), P2(-29, -54)]
}
@inline(__always) private func f1(_ x: Double) -> Double { jsRound(x * 10) / 10 }

/// 脸的贴图：像素画在调用方给的内存里（RGBA，每行 size*4 字节），从上往下
final class FaceSheet {
    static let span = 600.0, u0 = -300.0, v0 = -175.0
    /// 眼睛、鼻子、嘴所在的那一块（像素）。面罩没变时只重画、只上传这一块
    static func feat(_ size: Int) -> (x: Int, y: Int, w: Int, h: Int) { (size / 8, size / 8, size * 3 / 4, (size * 453 + 1023) / 1024) }
    static func color(_ hex: UInt32) -> CGColor { CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [Double(hex >> 16) / 255, Double(hex >> 8 & 255) / 255, Double(hex & 255) / 255, 1])! }
    private static let inks = [0, 0x231f20, 0xfff9ef, 0xc5cf52, 0xf48b7e, 0x5b2a2c, 0xee8f86, 0xc9655f].map { color($0) }, earInk = color(0xae8075)
    private let g: CGContext
    init(_ memory: UnsafeMutableRawPointer, _ n: Int) {
        let k = Double(n) / FaceSheet.span; g = CGContext(data: memory, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        g.translateBy(x: 0, y: Double(n)); g.scaleBy(x: k, y: -k); g.translateBy(x: -FaceSheet.u0, y: -FaceSheet.v0); g.setLineCap(.round); g.setLineJoin(.round) }
    /// 底子：面罩、后脑和耳朵取色的地方
    func base(_ art: FaceArt) {
        let U0 = FaceSheet.u0, V0 = FaceSheet.v0, W = FaceSheet.span, ink = FaceSheet.inks[1]; func box(_ c: CGColor, _ x: Double, _ y: Double, _ w: Double, _ h: Double) { g.setFillColor(c); g.fill(CGRect(x: x, y: y, width: w, height: h)) }
        box(FaceSheet.inks[2], U0, V0, W, 365); box(ink, U0, 190, W, W); box(ink, U0, V0, -U0 - 180, 50 - V0); box(ink, 180, V0, 300, 50 - V0); box(ink, U0, V0, 205, 20 - V0); box(ink, 95, V0, 205, 20 - V0); box(ink, U0, V0, W, 83) // 脸的外缘先铺好底色，曲面边缘和后脑从这里取色
        box(FaceSheet.inks[4], 200, 320, 90, 90) // 肉垫从这里取色
        g.setFillColor(FaceSheet.earInk); g.move(to: CGPoint(x: -94, y: 316)); g.addQuadCurve(to: CGPoint(x: -14, y: 235), control: CGPoint(x: -29, y: 223)); g.addQuadCurve(to: CGPoint(x: -15, y: 359), control: CGPoint(x: 6, y: 260)); g.closePath(); g.fillPath()
        run(art, 0, art.eyes) }
    func features(_ art: FaceArt) { run(art, art.eyes, art.c.count) }
    private func run(_ art: FaceArt, _ from: Int, _ to: Int) {
        typealias O = FaceArt.Op; g.saveGState(); defer { g.restoreGState() }; g.clip(to: CGRect(x: FaceSheet.u0, y: FaceSheet.v0, width: FaceSheet.span, height: 340))
        art.c.withUnsafeBufferPointer { c in var i = from; func pt(_ k: Int) -> CGPoint { CGPoint(x: c[i + k], y: c[i + k + 1]) }
            var P = CGMutablePath()
            while i < to { switch c[i] {
                case O.move: P.move(to: pt(1)); i += 3
                case O.line: P.addLine(to: pt(1)); i += 3
                case O.quad: P.addQuadCurve(to: pt(3), control: pt(1)); i += 5
                case O.cubic: P.addCurve(to: pt(5), control1: pt(1), control2: pt(3)); i += 7
                case O.close: P.closeSubpath(); i += 1
                case O.oval: g.setFillColor(FaceSheet.inks[Int(c[i + 5])]); g.fillEllipse(in: CGRect(x: c[i + 1] - c[i + 3], y: c[i + 2] - c[i + 4], width: 2 * c[i + 3], height: 2 * c[i + 4])); i += 6
                case O.push: g.saveGState(); g.translateBy(x: c[i + 1], y: c[i + 2]); g.scaleBy(x: 1, y: c[i + 3]); i += 4
                case O.pop: g.restoreGState(); i += 1
                default: g.setAlpha(c[i + 4]); if c[i + 1] != 0 { g.setFillColor(FaceSheet.inks[Int(c[i + 1])]); g.addPath(P); g.fillPath() }
                    if c[i + 2] != 0 { g.setStrokeColor(FaceSheet.inks[Int(c[i + 3])]); g.setLineWidth(c[i + 2]); g.addPath(P); g.strokePath() }; g.setAlpha(1); P = CGMutablePath(); i += 5 } } } }
}

/// 头的曲面
final class CatHead {
    static func uv(_ x: Double, _ y: Double) -> P2 { P2((x - FaceSheet.u0) / FaceSheet.span, (y - FaceSheet.v0) / FaceSheet.span) }
    static let PAD = uv(245, 365)
    private static let N = 14, W = 72, L = 7, E = 96, front = 138.0, back = 142.0, bias = 400.0, C0 = P2(0, -6), ROOT = 0.9, BACK = uv(-250, 300) // 头的前后半深；bias：整个头沿视线提前，永远画在身体前面；BACK：耳背的颜色
    /// 曲面上的一点：位置和取色
    private struct Dot { var x, y, z, u, v: Double }
    private(set) var art = FaceArt()
    private var path: [P2] = [], jaw = -1.0, rim = [Double](repeating: 0, count: W), dirs: [P2] = (0..<W).map { let a = 2 * PI * Double($0) / Double(W); return P2(cos(a), sin(a)) }
    private var shell = [Dot](repeating: Dot(x: 0, y: 0, z: 0, u: 0, v: 0), count: (2 * N + 2) * W), thin = [Double](repeating: 1, count: W)
    private var ear = [[Dot]](repeating: [Dot](repeating: Dot(x: 0, y: 0, z: 0, u: 0, v: 0), count: (2 * L + 3) * E), count: 2), earKey = [P2(9, 9), P2(9, 9)], poly: [P2] = [], bent = [P3](repeating: P3(), count: (L + 1) * E), flatEar = [P2](repeating: P2(), count: (L + 1) * E)
    private static func cub(_ a: P2, _ b: P2, _ c: P2, _ d: P2, _ t: Double) -> P2 { let s = 1 - t, x = a * (s * s * s) + b * (3 * s * s * t); return x + c * (3 * s * t * t) + d * (t * t * t) }
    private static func qua(_ a: P2, _ b: P2, _ c: P2, _ t: Double) -> P2 { cub(a, a + (b - a) * 2 / 3, c + (b - c) * 2 / 3, c, t) }
    private static func snout(_ x: Double, _ y: Double, _ s: Double) -> Double { 44 * exp(-sq((x - 3) / 72) - sq((y - 58) / 44)) * s }
    /// 耳朵外缘，沿长度均匀取点：方向和离中心多远
    private static let EAR: [P3] = { let k: [P2] = [P2(52, -105), P2(151, -231), P2(179, -211), P2(214, -175), P2(182, -26)]; var p = [k[0]]; for i in 1...24 { p.append(qua(k[0], k[1], k[2], Double(i) / 24)) }; for i in 1...24 { p.append(qua(k[2], k[3], k[4], Double(i) / 24)) }; p.append(k[0])
        var d = [0.0]; for i in 1..<p.count { let e = p[i] - p[i - 1]; d.append(d[i - 1] + (e * e).sum().squareRoot()) }
        return (0..<E).map { j in let s = d[d.count - 1] * Double(j) / Double(E); var i = 1; while d[i] < s { i += 1 }; let w = d[i] - d[i - 1], q = L2(p[i - 1], p[i], (s - d[i - 1]) / (w == 0 ? 1 : w)) - P2(140, -118), r = (q * q).sum().squareRoot(); return P3(q[0] / r, q[1] / r, r) } }()

    /// 头的正脸形状由脸的外轮廓和张嘴定，同一张脸接着用，每帧只转。返回变没变
    private func form() -> Bool {
        if path == art.rim && jaw == art.jaw { return false }; path = art.rim; jaw = art.jaw; let k = path, C0 = CatHead.C0, N = CatHead.N, W = CatHead.W
        poly.removeAll(keepingCapacity: true); poly.append(k[0]); for i in 1...40 { poly.append(CatHead.cub(k[0], k[1], k[2], k[3], Double(i) / 40)) }; for i in 1...40 { poly.append(CatHead.cub(k[3], k[4], k[5], k[0], Double(i) / 40)) }
        for w in 0..<W { let d = dirs[w]; var best = 0.0; for i in 0..<poly.count { let p = poly[i], e = poly[i + 1 == poly.count ? 0 : i + 1] - p, den = d[0] * e[1] - d[1] * e[0]; if abs(den) < 1e-9 { continue }; let q = p - C0, r = (q[0] * e[1] - q[1] * e[0]) / den, u = (q[0] * d[1] - q[1] * d[0]) / den; if u >= -1e-6 && u <= 1 + 1e-6 { best = max(best, r) } }
            rim[w] = best - 3.5 + jaw * pow(max(0, d[1]), 5) } // 张大嘴时下巴跟着往下
        for r in 0..<(2 * N + 2) { let behind = r > N, i = behind ? 2 * N + 1 - r : r, a = PI / 2 * Double(i) / Double(N), s = max(1e-3, sin(a)), c = cos(a) // 前半是脸，后半只有上黑下白；边缘重复一圈，前后两半的贴图不串色
            for w in 0..<W { let d = dirs[w], X = d[0] * rim[w], x = C0[0] + X * s, y = C0[1] + d[1] * rim[w] * s, ye = r == N + 1 ? C0[1] + d[1] * rim[w] : y
                let t = !behind ? CatHead.uv(x, y) : abs(X) >= 100 ? CatHead.uv(X < 0 ? -245 : 245, ye) : CatHead.uv(X * 2.45, ye > 55 ? 165 : -160) // 后脑取色：正中几列慢慢从左边界过到右边界，只取上面的黑和下面的白
                shell[r * W + w] = Dot(x: x, y: y, z: r <= N + 1 ? CatHead.front * c + CatHead.snout(x, y, c) : -CatHead.back * c, u: t[0], v: t[1]) } }
        return true }
    /// 这个方向上头有多宽
    private func edge(_ dx: Double, _ dy: Double) -> Double { let n = CatHead.W, t0 = atan2(dy, dx) / (2 * PI) * Double(n), t = (t0.truncatingRemainder(dividingBy: Double(n)) + Double(n)).truncatingRemainder(dividingBy: Double(n)), i = Int(t); return lerp(rim[i], rim[(i + 1) % n], t - Double(i)) }

    func add(_ M: CatMesh, _ p: Pose, _ H: HeadAt) {
        art.write(p); let fresh = form(), v = p.v, q = p.q, a = (1 + q) / 2, ears = P2(a * p.ears[0] + (1 - a) * p.ears[1], a * p.ears[1] + (1 - a) * p.ears[0])
        let turn = H.turn, pit = H.pitch, roll = ((-3 - 14 * v.tilt + 3 * v.h) * q + 5 * sin(turn) + H.lean) * PI / 180, h = H.at, cy = cos(turn), sy = sin(turn), cp = cos(pit), sp = sin(pit), big = 1 + 0.16 * v.loom, cr = cos(roll) * big, sr = sin(roll) * big
        @inline(__always) func at(_ x: Double, _ y: Double, _ z: Double) -> P3 { let x1 = x * cy + z * sy, z1 = z * cy - x * sy, y1 = y * cp + z1 * sp, z2 = z1 * cp - y * sp + CatHead.bias; return P3(h[0] + (x1 * cr - y1 * sr), h[1] + z2, h[2] - (x1 * sr + y1 * cr) + K * z2) }
        /// 摊平的一片曲面，转好放下
        func lay(_ Q: [Dot], _ col: Int, _ push: Double, _ thin: [Double]?) { let n0 = M.n; Q.withUnsafeBufferPointer { Q in var j = 0; for d in Q { let r = at(d.x, d.y, d.z); M.put(r[0], r[1], r[2], 0, 0, push, thin?[j] ?? 1, d.u, d.v, 1); j = j + 1 == col ? 0 : j + 1 } }; M.quads(n0, Q.count / col, col) }
        let C0 = CatHead.C0, down = H.down * (1 - wave(((turn * turn + pit * pit).squareRoot() - 0.04) / 0.26)) // 睡姿的耳朵放得靠后；头一转开就回到平常的位置，耳根不露方角
        M.part(); let on = wave(down / 0.05); for w in 0..<CatHead.W { var root = 0.0; if on > 0 && down < 1 { let d = dirs[w], a = atan2(-d[1], abs(d[0])) * 180 / PI; root = wave((a - 6) / 8) * wave((62 - a) / 8) }; thin[w] = 1 - root * on * (1 - down) } // 睡姿照原稿，墨线压在耳根上；抬头、转头时耳根那一段由粗到细消失
        lay(shell, CatHead.W, -240 * (1 - on), thin)
        /* 耳根钉在头里：耳根那条边不跟着耳朵转，并且收进头的体积。头怎么转、耳朵怎么压，露在外面的都只有从头里长出来的那一段 */
        func sink(_ x: Double, _ y: Double, _ z: Double, _ k: Double) -> P3 { let d = P2(x, y) - C0, e = (d * d).sum().squareRoot() / edge(d[0], d[1]), R = CatHead.ROOT, q = lerp(1, min(1, R / e), k), m = CatHead.back * max(0, R * R - sq(e * q)).squareRoot(); return P3(C0[0] + d[0] * q, C0[1] + d[1] * q, lerp(z, max(z, -m), k)) }
        let L = CatHead.L, E = CatHead.E
        for s in 0..<2 { let j = s == 0 ? -1.0 : 1.0, an = ears[s] * 31 * PI / 180; M.part() // 耳：有厚度的一片，外缘比内缘靠后，所以转头时近的一只宽、远的一只窄
            if fresh || abs(earKey[s][0] - an) >= 1e-12 || earKey[s][1] != down { earKey[s] = P2(an, down)
                for i in 0...L { let g = max(1e-3, Double(i) / Double(L)); for e in 0..<E { let r = CatHead.EAR[e], x = 140 + r[0] * (r[2] - 7) * g, y = -118 + r[1] * (r[2] - 7) * g, dx = x - 132, dy = y + 83, up = (x - 52) * 0.52 - (y + 105) * 0.855, a1 = an * wave((up + 4) / 78), ca = cos(a1), sa = sin(a1), X = 132 + dx * ca - dy * sa, Y = -83 + dx * sa + dy * ca, z = -14 - 75 * down - (x - 110) * 0.32
                    bent[i * E + e] = up < 14 ? sink(X, Y, z, 1 - wave(up / 14)) : P3(X, Y, z); flatEar[i * E + e] = P2(x, y) } } // 离耳根远的不用往头里收；正反两面是同一批点，只算一次
                for k in 0..<(2 * L + 3) { let i = k <= L ? k : k == L + 1 ? L : 2 * L + 2 - k, g = max(1e-3, Double(i) / Double(L)); for e in 0..<E { let r = bent[i * E + e], f = flatEar[i * E + e], c = k <= L ? CatHead.uv(f[0] - 180, f[1] + 420) : CatHead.BACK // 边缘重复一圈，正反两面的颜色不串
                    ear[s][k * E + e] = Dot(x: j * r[0], y: r[1], z: k <= L + 1 ? r[2] + 5 * (g * g - 1) : r[2] - 4 - 40 * (1 - g * g).squareRoot(), u: c[0], v: c[1]) } } }
            lay(ear[s], E, 0, nil) }
        func face(_ x: Double, _ y: Double) -> Double { let d = P2(x, y) - C0, c = max(0, 1 - (d * d).sum() / sq(edge(d[0], d[1]))).squareRoot(); return CatHead.front * c + CatHead.snout(x, y, c) }
        let wk = v.whisk; for j in [-1.0, 1.0] { for i in 0..<3 { let n = Double(i), A = P2(j * 134, 48 + n * 12), z0 = face(A[0], A[1]) + 5, B = P2(A[0] + j * 39, A[1] - 11 + n * 6 - 12 * wk), D = P2(A[0] + j * (102 - 14 * abs(wk)), A[1] - 5 + n * 15 - (30 + 9 * (1 - n)) * wk) // 胡须：从脸颊长出来，往外往后
            M.part(plain: true); M.limb(9, cap: 4, seg: 12) { u in let o = CatHead.qua(A, B, D, u); return Ring(c: at(o[0], o[1], z0 - (70 - 60 * wk) * u * u), U: UPZ, a: 2.6, b: 2.6, k: 99) } } } }
}
private let UPZ = P3(0, 0, 1)
