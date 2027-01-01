// 睡姿的轮廓：每个部件给出两条边（从根到梢），网格把一圈圈截面压到两条边之间。
// 数字来自认可的睡姿原稿。坐标在“朝左”的空间，头在左，地面约 y=655。对应 rest.js、shapes.js 和 engine.js 里的参考造型
import Foundation
typealias Curve = [P2]
@inline(__always) func wave(_ x: Double) -> Double { let u = clamp(x); return u * u * (3 - 2 * u) }
@inline(__always) func hyp(_ p: P2) -> Double { (p * p).sum().squareRoot() }

enum Rest3 {
    /// A 是截面 sin=-1 的一侧，B 是 sin=+1 的一侧
    struct Edge { var A: Curve, B: Curve
        func map(_ f: (P2) -> P2) -> Edge { Edge(A: A.map(f), B: B.map(f)) }
        var mid: Curve { A.indices.map { L2(A[$0], B[$0], 0.5) } }
        static func mix(_ a: Edge, _ b: Edge, _ t: Double) -> Edge { t <= 0 ? a : t >= 1 ? b : Edge(A: a.A.indices.map { L2(a.A[$0], b.A[$0], t) }, B: a.B.indices.map { L2(a.B[$0], b.B[$0], t) }) } }
    static let near = 0, far = 1, hind = 2, hide = 3
    /// leg、paw 按 近前 远前 近后 远后 排；paw 是爪心和两个半径；toe 是近前、远前各两条趾线，每条三点
    struct Shapes { var torso: Edge, tail: Edge, neck: Edge, leg: [Edge], paw: [SIMD4<Double>], toe: [P2] }
    /// 各部件的圈数，和 PaintBuild 里 limb 的调用一致
    enum N { static let torso = 48 + 18, tail = 26 + 18, hind = 20 + 18, front = 20 + 18, neck = 7 + 18 }

    // MARK: 曲线
    /// 在 out 后面接上一段贝塞尔（三点或四点），取 n 个点；skip 不要头一个
    static func seg(_ out: inout Curve, _ a: P2, _ b: P2, _ c: P2, _ n: Int, skip: Bool = false) { seg(&out, a, b, c, nil, n, skip: skip) }
    static func seg(_ out: inout Curve, _ a: P2, _ b: P2, _ c: P2, _ d: P2?, _ n: Int, skip: Bool = false) {
        for i in (skip ? 1 : 0)..<n { let t = Double(i) / Double(n - 1); var x = L2(a, b, t), y = L2(b, c, t)
            if let d { let z = L2(c, d, t); x = L2(x, y, t); y = L2(y, z, t) }; out.append(L2(x, y, t)) } }
    /// 按长度均匀取 n 个点；tip>1 越靠近梢越密，圆角不起棱
    static func even(_ p: Curve, _ n: Int, _ tip: Double = 1) -> Curve {
        if p.count < 2 { return Curve(repeating: p.first ?? P2(0, 0), count: n) }
        return withUnsafeTemporaryAllocation(of: Double.self, capacity: p.count) { d in
            d[0] = 0; for i in 1..<p.count { d[i] = d[i - 1] + hyp(p[i] - p[i - 1]) }
            var j = 1; let e = p.count - 1, T = d[e]
            return Curve(unsafeUninitializedCapacity: n) { o, m in m = n
                for i in 0..<n { let u = Double(i) / Double(n - 1), s = T * (tip == 1 ? u : 1 - pow(1 - u, tip)); while j < e && d[j] < s { j += 1 }; let w = d[j] - d[j - 1]; o[i] = L2(p[j - 1], p[j], clamp((s - d[j - 1]) / (w == 0 ? 1 : w))) } } } }
    /// 整条往里收 d
    static func inset(_ p: Curve, _ d: Double, open: Bool = false) -> Curve {
        let n = p.count; var A = 0.0; for i in 0..<n { let q = p[i], r = p[i + 1 == n ? 0 : i + 1]; A += q[0] * r[1] - r[0] * q[1] }; let s = A > 0 ? d : -d
        return p.indices.map { i in let a = i > 0 ? p[i - 1] : open ? p[0] : p[n - 1], b = i < n - 1 ? p[i + 1] : open ? p[n - 1] : p[0], v = P2(-(b[1] - a[1]), b[0] - a[0]), l = hyp(v); return p[i] + v * (s / (l == 0 ? 1 : l)) } }
    private static func best(_ p: Curve, _ f: (P2) -> Double) -> Int { var k = 0, m = f(p[0]); for i in 1..<p.count { let q = f(p[i]); if q > m { m = q; k = i } }; return k } // 最大的那一点
    /// 开口的腿：从一侧根部走到梢再回另一侧根部。live 0～1：腿正在变形，梢头落在两点之间也算得出，连着挪；停稳了是 0，照原稿
    static func openLeg(_ path: Curve, _ d: Double, live: Double = 0) -> Edge {
        let p = inset(path, d, open: true), c = L2(p[0], p[p.count - 1], 0.5), k = min(p.count - 2, max(1, best(p) { hyp($0 - c) })), a = hyp(p[k - 1] - c), b = hyp(p[k] - c), e = hyp(p[k + 1] - c), w = a - 2 * b + e
        let f = Double(k) + live * min(0.5, max(-0.5, 0.5 * (a - e) / (w == 0 ? 1 : w))), i = Int(f.rounded(.down)), z = L2(p[i], p[i + 1], f - Double(i))
        var A = Curve(p[..<Int(f.rounded(.up))]); A.append(z); var B = Curve(p[(i + 1)...].reversed()); B.append(z); return Edge(A: even(A, N.front, 1.7), B: even(B, N.front, 1.7)) }
    /// 闭合的块：从 i 到 j 分成两条边。先走的一条放 B
    private static func split(_ p: Curve, _ i: Int, _ j: Int, _ n: Int, _ tip: Double = 1) -> Edge {
        let m = p.count; var a = Curve(), b = Curve(); a.reserveCapacity(m); b.reserveCapacity(m); var k = i; while true { a.append(p[k]); if k == j { break }; k = (k + 1) % m }; k = i; while true { b.append(p[k]); if k == j { break }; k = (k + m - 1) % m }
        return Edge(A: even(b, n, tip), B: even(a, n, tip)) }

    // MARK: 认可的睡姿
    static func top(_ h: Double, _ b: Double) -> Double { 410 - 138 * h - 4 * b }
    static func head(_ h: Double, _ b: Double) -> P2 { P2(310 - 17 * h, 462 - 169 * h - 6 * b) }
    static func shapes(_ h: Double, _ b: Double) -> Shapes {
        let y = top(h, b), a = b; var c = Curve(); c.reserveCapacity(170)
        seg(&c, P2(279, 500), P2(277, 243 - 25 * h - 7 * b), P2(650, 182 - 7 * b), P2(766, 366), 60); seg(&c, P2(766, 366), P2(892, 552), P2(741, 656), P2(633, 650), 60, skip: true); c += even([P2(633, 650), P2(306, 646)], 30).dropFirst(); c += even([P2(306, 646), P2(279, 500)], 14).dropFirst().dropLast()
        var p = inset(c, 7); let torso = split(p, best(p) { -$0[0] }, best(p) { $0[0] }, N.torso)
        c.removeAll(keepingCapacity: true); seg(&c, P2(700, 486), P2(920, 478), P2(920, 717 - 50 * a), P2(703, 658 - 32 * a), 60); seg(&c, P2(703, 658 - 32 * a), P2(617, 630 - 21 * a), P2(661, 572 - 16 * a), P2(709, 592 - 34 * a), 40, skip: true); seg(&c, P2(709, 592 - 34 * a), P2(814, 627 - 40 * a), P2(844, 554), P2(714, 551), 60, skip: true)
        p = inset(c, 7, open: true); var k = 60; for q in 60..<99 where p[q][0] < p[k][0] { k = q }; let tail = Edge(A: even(Curve(p[k...].reversed()), N.tail), B: even(Curve(p[...k]), N.tail))
        let hind = Rest3.thigh, sh = Rest3.thighFar
        c.removeAll(keepingCapacity: true); seg(&c, P2(335, y + 94), P2(340, 535), P2(282, 606), 30); seg(&c, P2(282, 606), P2(257, 621), P2(225, 627), P2(224, 654), 24, skip: true); seg(&c, P2(224, 654), P2(219, 696), P2(319, 711), P2(363, 650), 40, skip: true); seg(&c, P2(363, 650), P2(439, 581), P2(505, 537), P2(498, y + 73), 40, skip: true); let nr = openLeg(c, 3.5)
        c.removeAll(keepingCapacity: true); seg(&c, P2(218, y), P2(190, 526), P2(133, 589), 40); seg(&c, P2(133, 589), P2(33, 635), P2(81, 695), P2(151, 678), 50, skip: true); seg(&c, P2(151, 678), P2(185, 673), P2(247, 587), P2(362, 599), 40, skip: true); let fr = openLeg(c, 3.5)
        // 白胸：从下摆到颈
        c.removeAll(keepingCapacity: true); seg(&c, P2(362, 599), P2(450, 627), P2(524, 584), P2(524, 500), 60); k = best(c) { -abs($0[0] - 440) }; var u = Curve(c[...k].reversed()); u.append(P2(218, y)); u.append(P2(350, y)); var w = Curve(c[k...]); seg(&w, P2(524, 500), P2(512, y + 62), P2(483, y), 24, skip: true); w.append(P2(350, y))
        return Shapes(torso: torso, tail: tail, neck: Edge(A: even(w, N.neck), B: even(u, N.neck)), leg: [nr, fr, hind, sh], paw: PAW, toe: TOE) }
    private static let PAW: [SIMD4<Double>] = [SIMD4(292, 652, 34, 20), SIMD4(122, 645, 30, 16), SIMD4(526, 636, 22, 9), SIMD4(660, 575, 14, 8)]
    private static let TOE: Curve = [P2(258, 681), P2(246, 658), P2(269, 645), P2(295, 685), P2(281, 664), P2(301, 650), P2(112, 675), P2(102, 656), P2(123, 645), P2(139, 678), P2(128, 656), P2(151, 647)]
    /// 后腿不随呼吸变，只算一次
    private static let thigh: Edge = { var c = Curve(); seg(&c, P2(563, 597), P2(559, 506), P2(645, 339), P2(743, 410), 50); seg(&c, P2(743, 410), P2(827, 474), P2(777, 614), P2(662, 636), 50, skip: true); seg(&c, P2(662, 636), P2(556, 665), P2(501, 657), 30, skip: true); seg(&c, P2(501, 657), P2(465, 647), P2(486, 614), P2(523, 615), 30, skip: true); c += even([P2(523, 615), P2(563, 597)], 6).dropFirst().dropLast()
        let p = inset(c, 3); return split(p, best(p) { -$0[1] }, best(p) { -$0[0] }, N.hind, 1.7) }()
    private static let thighFar = thigh.map { P2(690 + ($0[0] - 660) * 0.5, 530 + ($0[1] - 530) * 0.5) }

    // MARK: 两条线之间过渡
    private static func wrap(_ a: Double) -> Double { a - 2 * PI * jsRound(a / (2 * PI)) }
    private static func angles(_ p: Curve) -> (a: [Double], l: [Double]) { var a = [Double](), l = [Double](); a.reserveCapacity(p.count); l.reserveCapacity(p.count)
        for i in 0..<(p.count - 1) { let d = p[i + 1] - p[i], r = hyp(d), q = r > 1e-3 ? atan2(d[1], d[0]) : i > 0 ? a[i - 1] : 0; a.append(i > 0 ? a[i - 1] + wrap(q - a[i - 1]) : q); l.append(r) }; return (a, l) }
    /// 逐段转角和段长插值，所以中途长度不缩、不自交。lift：从卷着放开时整条先绕根部抬起再放下，不扫到地面以下
    static func swing(_ P: Curve, _ Q: Curve, _ t: Double, lift: Bool = false) -> (p: Curve, turn: Double, A: [Double], pa: [Double], qa: [Double]) {
        let p = angles(P), q = angles(Q), k = q.a[0] - p.a[0] - wrap(q.a[0] - p.a[0]), f = lift ? -1.22 * max(0, 1 - t / 0.9) * wave(t / 0.16) : 0
        let A = p.a.indices.map { p.a[$0] + (q.a[$0] - k - p.a[$0]) * t }; var z = L2(P[0], Q[0], t), o = [z]; o.reserveCapacity(P.count)
        for i in A.indices { let r = p.l[i] + (q.l[i] - p.l[i]) * t; z += P2(cos(A[i] + f) * r, sin(A[i] + f) * r); o.append(z) }; return (o, f, A, p.a, q.a) }
    static func swingEdge(_ a: Edge, _ b: Edge, _ t: Double, lift: Bool = true) -> Edge {
        if t <= 0 { return a }; if t >= 1 { return b }; let w = swing(a.mid, b.mid, t, lift: lift), n = a.A.count; var o = a
        for i in 0..<n { let j = min(i, n - 2), u = (a.B[i] - a.A[i]) / 2, v = (b.B[i] - b.A[i]) / 2, lu = hyp(u), lv = hyp(v), du = wrap(atan2(u[1], u[0]) - w.pa[j]), dv = wrap(atan2(v[1], v[0]) - w.qa[j]), d = w.A[j] + w.turn + du + wrap(dv - du) * t, r = lu + (lv - lu) * t, h = P2(cos(d) * r, sin(d) * r); o.A[i] = w.p[i] - h; o.B[i] = w.p[i] + h }
        return o }

    // MARK: 在趴姿的边线上叠加
    /// 坐着时远侧后脚正好在近侧后面，不从两条腿的缝里露一角
    static func sit(_ o: inout Shapes, _ k: Double) { if k > 0 { o.leg[hide] = Edge.mix(o.leg[hide], o.leg[hind].map { P2($0[0] - 26 + 38 * clamp((640 - $0[0]) / 90), $0[1] - 9) }, k) } }
    static func tail(_ o: inout Shapes, _ line: Curve, _ k: Double) { let p = inset(line, 7, open: true); o.tail = swingEdge(o.tail, Edge(A: even(Curve(p[35...].reversed()), N.tail), B: even(Curve(p[...35]), N.tail)), k) }
    static func tuck(_ o: inout Shapes, _ k: Double) { o.leg[near] = Edge.mix(o.leg[near], TUCK[0], k); o.leg[far] = Edge.mix(o.leg[far], TUCK[1], k); o.paw[near] += (SIMD4(400, 640, 24, 10) - o.paw[near]) * k; o.paw[far] += (SIMD4(385, 634, 22, 10) - o.paw[far]) * k }
    /// 揣手：前臂折在胸口下面，爪子往里收。外沿就是胸口的轮廓，里侧那条边到了末梢才看得见，是折起来的一道褶
    private static let TUCK: [Edge] = [P2(0, 0), P2(-11, -8)].map { d in
        var a = Curve(), b = Curve(), c = Curve(); seg(&a, P2(284, 480), P2(262, 520), P2(252, 570), P2(252, 616), 30); seg(&a, P2(252, 616), P2(252, 652), P2(274, 661), P2(318, 661), 16, skip: true); seg(&b, P2(318, 661), P2(380, 662), P2(452, 664), P2(452, 642), 40); seg(&c, P2(452, 642), P2(450, 612), P2(372, 600), P2(350, 490), 30)
        return openLeg((even(a, 22) + even(b, 26) + even(c, 22)).map { $0 + d * clamp(($0[1] - 500) / 100) }, 3.5) }
    /// 翻身：身子一段一段塌平；腿整条跟着肩和胯转，趴着时的样子只在离开地面那一小会儿里化掉
    static func roll(_ o: inout Shapes, _ F: Roll, _ b: Double) {
        let p = inset(F.flat(b), 7), s = split(p, best(p) { -$0[0] }, best(p) { $0[0] }, N.torso), T = o.torso, h = T.A.indices.map { F.drop((T.A[$0][0] + T.B[$0][0]) / 2) }
        for i in h.indices { o.torso.A[i] = L2(T.A[i], s.A[i], h[i]); o.torso.B[i] = L2(T.B[i], s.B[i], h[i]) }
        for q in 0..<4 { let k = 1 - F.gone(q), front = q < 2; func line(_ c: Curve) -> Edge { if front { return openLeg(c, 3.5, live: k) }; let z = inset(c, 3); let s = split(z, z.count - 10, 35, N.hind, 1.4); return Edge(A: s.B, B: s.A) }
            var now = line(F.line(F.k[q], q)); let was = line(F.line(F.k0[q], q)), e = o.leg[q]; for i in now.A.indices { now.A[i] += (e.A[i] - was.A[i]) * k; now.B[i] += (e.B[i] - was.B[i]) * k }; o.leg[q] = now
            let c = F.k[q][2], c0 = F.k0[q][2], r = LEGS[q].w[2], w = o.paw[q]; o.paw[q] = SIMD4(c[0] + (w[0] - c0[0]) * k, c[1] + (w[1] - c0[1]) * k, r + (w[2] - r) * k, r * 0.92 + (w[3] - r * 0.92) * k) }
        o.neck = Edge.mix(o.neck, RINGNECK, h[0]) }
    private static let RINGNECK: Edge = { func ring(_ c: Double) -> Curve { (0..<N.neck).map { let a = PI * Double($0) / Double(N.neck - 1); return P2(446 + 92 * c * sin(a), 505 + 124 * cos(a)) } }; return Edge(A: ring(1), B: ring(-1)) }()
    /// 挠耳朵时大腿让开：脚抬走了，屁股底下是圆的
    static func scratch(_ o: inout Shapes, _ k: Double) { if k <= 0 { return }
        o.leg[hind] = o.leg[hind].map { q in let c = clamp((q[1] - 560) / 95), u = c * c, E = 590 + 50 * u, w = 22 - 20 * u; return P2(q[0] < E ? q[0] + (E - w * (1 - exp((q[0] - E) / w)) - q[0]) * k : q[0], q[1] - 26 * u * k * clamp((E - q[0]) / 60)) }
        o.paw[hind] += (SIMD4(672, 612, 16, 8) - o.paw[hind]) * k }

    // MARK: 搭着台沿垂下去
    @inline(__always) private static func rot(_ v: P2, _ t: Double) -> P2 { let u = cos(t), w = sin(t); return P2(v[0] * u - v[1] * w, v[0] * w + v[1] * u) }
    private struct Hung { var e: Edge, c: Curve, to: Curve, f: [Double]
        func go(_ p: P2) -> P2 { var i = 0; for j in c.indices where hyp(c[j] - p) < hyp(c[i] - p) { i = j }; return to[i] + rot(p - c[i], f[i]) } }
    private static func hang(_ e: Edge, _ edge: P2, _ ys: Double, _ k: Double = 1) -> Hung? {
        let c = e.mid, tip = c[c.count - 1], s0 = tip[0] < edge[0] + 12 ? -1.0 : tip[0] > edge[1] - 12 ? 1 : 0, all = min(1.5, max(0, atan2((tip[0] - c[0][0]) * s0, tip[1] - c[0][1]))) * k; if s0 == 0 || !(all > 0) { return nil }
        let E = s0 < 0 ? edge[0] + 12 : edge[1] - 12; var o = Hung(e: e, c: c, to: c, f: [Double](repeating: 0, count: c.count)), z = c[0], g = 0.0
        for i in c.indices { let q = c[i]; g = max(g, wave(s0 * (q[0] - E) / 60) * wave((160 - ys + q[1]) / 90)); let t = s0 * all * g; o.f[i] = t; if i > 0 { z += rot(q - c[i - 1], t) }; let h = rot(e.B[i] - q, t); o.to[i] = z; o.e.A[i] = z - h; o.e.B[i] = z + h }; return o }
    /// 伸出台面两头的部分搭着沿垂下去。从根部起一节一节转，每节长短、粗细都不变，根部不动。
    /// edge：台面两头在原稿坐标里的 x；loose：尾巴放开了多少，卷着的不垂
    static func drape(_ o: inout Shapes, _ edge: P2, _ loose: Double) {
        for (n, ys) in [(near, 694.0), (far, 686.0)] { guard let h = hang(o.leg[n], edge, ys) else { continue }; o.leg[n] = h.e; let at = h.go(P2(o.paw[n][0], o.paw[n][1])); for i in (n * 6)..<(n * 6 + 6) { o.toe[i] = h.go(o.toe[i]) }; o.paw[n][0] = at[0]; o.paw[n][1] = at[1] }
        if loose > 0, let h = hang(o.tail, edge, 668, loose) { o.tail = h.e } }

    // MARK: 团成圆
    /// 脊柱在地面上弯成一圈：肩在头后面，背从后面绕过去，胯转到身侧，前面由头、后腿和尾巴合上
    private static let FLAT = 0.35, RC = P2(555, 556), RR = 174.0, ARC = P2(-1.05, 2.1), HIGH = 0.82, TC = P2(614, 588), TR = P2(180, 196 * 0.35), TUP = 150.0, TEND = 2.46, TLEN = 432.0, TW = 34.0
    /// 这一圈的轮廓：沿脊柱放一串圆，从中心往四周看，最外面到哪
    private static func coil(_ T: Edge) -> (up: Curve, lo: Curve) {
        let n = T.A.count - 1, h = T.A.indices.map { hyp(T.A[$0] - T.B[$0]) / 2 }, p0 = ARC[0], p1 = ARC[1], O = P2(RC[0], RC[1] - 70), e = HIGH; func thick(_ u: Double) -> Double { let x = Double(n) * u, i = Int(x); return h[i] + (h[i + 1] - h[i]) * (x - Double(i)) }
        let back = thick(0.82), fore = thick(0.2), D: [P3] = (0..<72).map { j in let f = p0 + 2 * PI * Double(j) / 72, u = (f - p0) / (p1 - p0), front = u <= 1 ? 0 : (f - p1) / (2 * PI + p0 - p1), r = u <= 1 ? thick(0.2 + 0.62 * u) : (back + (fore - back) * front) * (1 - 0.42 * sin(PI * front)) // 前面是收着的腿，细一些
            let cx = RC[0] + RR * sin(f) - O[0], cy = (RC[1] - FLAT * RR * cos(f) - e * r - O[1]) / e; return P3(cx, cy, cx * cx + cy * cy - r * r) }
        func edge(_ s: Double) -> Curve { (0...n).map { i in let a = PI * Double(i) / Double(n), x = -cos(a), y = s * sin(a) / e, l = x * x + y * y; var t = 0.0; for d in D { let b = (d[0] * x + d[1] * y) / l, q = b * b - d[2] / l; if q > 0 { t = max(t, b + q.squareRoot()) } }; return P2(O[0] + t * x, O[1] + t * y * e) } }
        return (edge(-1), edge(1)) }
    private static func on(_ a: Double) -> P2 { a < 0 ? P2(TC[0] + TR[0] + 24 * sq(sin(a)), TC[1] + TUP * sin(max(a, -1.5))) : P2(TC[0] + TR[0] * cos(a), TC[1] + TR[1] * sin(a)) } // 到了身侧就往上拐，接进臀里
    /// 尾巴那条弧，从鼻尖往回走，每走 .004 弧度记一次走了多远
    private static let WALK: (s: [Double], q: Curve) = { var a = TEND, q = on(a), s = [0.0], c = [q]; while s[s.count - 1] < TLEN + 2 { a -= 0.004; let e = on(a); s.append(s[s.count - 1] + hyp(q - e)); q = e; c.append(e) }; return (s, c) }()
    static func curl(_ o: inout Shapes, _ k: Double) {
        if !(k > 0) { return }; let c = o.tail.mid, n = c.count; var D = [0.0], m = c; for i in stride(from: n - 1, to: 0, by: -1) { D.append(D[D.count - 1] + hyp(c[i] - c[i - 1])) }; let full = D[n - 1]; for i in D.indices { D[i] = D[i] * TLEN / full } // 尾巴定长，不随呼吸伸缩
        var w = 0; for i in stride(from: n - 1, through: 0, by: -1) { let g = D[n - 1 - i]; while WALK.s[w] < g { w += 1 }; m[i] = WALK.q[w] }
        var g = o.tail; for i in 0..<n { let q = m[i], d = m[min(n - 1, i + 1)] - m[max(0, i - 1)], l0 = hyp(d), l = l0 == 0 ? 1 : l0, z = D[n - 1 - i], w = TW * max(0, 1 - sq(max(0, 1 - z / TW))).squareRoot() * (0.25 + 0.75 * wave((D[n - 1] - z) / D[n - 1] * 4)), h = P2(-d[1] / l * w, d[0] / l * w); g.A[i] = q + h; g.B[i] = q - h } // 梢头是圆的；尾根细一点，没在臀的黑毛里
        var T = swingEdge(o.tail, g, k, lift: false); let f = -0.75 * pow(k, 0.3) * (1 - pow(k, 4)); for i in 0..<n { let d = (T.A[i][1] + T.B[i][1]) / 2 - 658, up = f * ((d + hyp(P2(d, 60))) / 2); T.A[i][1] += up; T.B[i][1] += up } // 途中贴着地面扫过来，不落到地面以下
        func to(_ x: Double, _ y: Double, _ r: Double) -> (P2) -> P2 { { $0 + (P2(x, y) - $0) * r * k } }; let paw = to(470, 610, 0.85), thigh = { (q: P2) in P2(q[0] - 72 * k, q[1] + 8 * k) } // 头埋到身子前面去了，脖子和折着的前臂跟着收进来；大腿收到肚子前面
        let N = (o.torso.A.count - 1) >> 1, top = o.torso.A[N][1] < o.torso.B[N][1], E = coil(o.torso)
        o.tail = T; for i in 0..<2 { let q = paw(P2(o.paw[i][0], o.paw[i][1])); o.paw[i] = SIMD4(q[0], q[1], o.paw[i][2] * (1 - k), o.paw[i][3] * (1 - k)); o.leg[i] = o.leg[i].map(paw) }; o.toe = o.toe.map(paw)
        o.torso = Edge.mix(o.torso, top ? Edge(A: E.up, B: E.lo) : Edge(A: E.lo, B: E.up), k); o.neck = o.neck.map(to(450, 570, 0.75)); o.leg[hind] = o.leg[hind].map(thigh); o.leg[hide] = o.leg[hide].map(thigh) }

    // MARK: 换姿势的变体
    /// 同一套部件整体微调，花纹跟着走（undo 是精确的反算）
    struct Bend { let Q: Double, S: Double, B: Double, va: Double, vb: Double, vh: Double, vl: Double, rise: Double, loaf: Double
        init?(_ v: V) { let w = v.w, ring = v.ring * w, vs = v.vs * w; Q = 1 + 0.32 * ring + 0.05 * v.loaf; va = v.va * w; vb = v.vb * w; vh = v.vh * w; vl = v.vl * w; rise = v.rise; loaf = v.loaf
            S = (1 + 0.1 * vs) * (1 - 0.78 * clamp(v.low / 215)) * (1 - 0.32 * ring) * (1 - 0.07 * v.loaf); B = 655 + 0.33 * v.low // 团成圆：身子转着圈趴平，又宽又低；揣手：整个往下坐、往两侧摊
            let any = abs(va) + abs(vs) + abs(vb) + abs(vh) + vl + v.low + rise + ring + loaf; if !(any > 1e-4) { return nil } }
        private func up(_ x: Double) -> Double { 1 + (52 * rise / 200 - 0.17 * loaf) * wave((640 - x) / 320) }
        func go(_ q: P2) -> P2 { let y = 655 - (655 - q[1]) * up(q[0]); return P2(560 + (q[0] - 560) * Q - va * 50 * clamp((655 - y) / 300), B - (655 - y) * S) }
        func undo(_ x: Double, _ y: Double) -> P2 { let y1 = 655 - (B - y) / S, x1 = 560 + (x + va * 50 * clamp((655 - y1) / 300) - 560) / Q; return P2(x1, 655 - (655 - y1) / up(x1)) }
        private func paw(_ k: Double, _ l: Double, _ q: P2) -> P2 { go(q) - P2(k, l) * wave((q[1] - 535) / 90) }
        func near(_ q: P2) -> P2 { paw(50 * vb, 20 * vl, q) }
        func far(_ q: P2) -> P2 { paw(-34 * vb, 0, q) }
        func hind(_ q: P2) -> P2 { var p = go(q); p[0] -= 44 * vh * wave((q[1] - 570) / 60) * wave((640 - q[0]) / 90); return p }
        func apply(_ o: inout Shapes) { let f = [near, far, hind, go]; o.torso = o.torso.map(go); o.tail = o.tail.map(go); o.neck = o.neck.map(go); for i in 0..<4 { o.leg[i] = o.leg[i].map(f[i]); let q = f[i](P2(o.paw[i][0], o.paw[i][1])); o.paw[i][0] = q[0]; o.paw[i][1] = q[1] }; for i in 0..<12 { o.toe[i] = f[i / 6](o.toe[i]) } } }

    // MARK: 放开的尾巴、趴着时的黑斑
    /// 坐着、趴着时放开的尾巴：平铺在身后的地上，尾梢抬起、拍打
    static func floorTail(_ v: V, _ t: Double) -> Curve {
        let n = 26, D = 345.0 / 25, beat = sin(t * 11) * 0.62 + sin(t * 11 * 0.5 + 1) * 0.38; var x = 716.0, z = 0.0, h = 0.0, c = Curve(), A = Curve(), B = Curve()
        for i in 0..<n { let u = Double(i) / 25, tp = v.tip * sin(t * 8 - u * 2) * 1.5 * pow(u, 4), g = (10 + 16 * v.lash * beat * u) * RAD, down = 62 * (1 - ease((u - 0.06) / 0.42)), up = ease((u - 0.4) / 0.6) * (30 + 42 * v.lash + v.lash * 48 * beat), e = (down - up) * RAD - tp
            if i > 0 { x += cos(e) * cos(g) * D; z += cos(e) * sin(g) * D; h -= sin(e) * D }; c.append(P2(x, 519 + 0.2 * z - h)) }
        for i in 0..<n { let d = c[min(n - 1, i + 1)] - c[max(0, i - 1)], l0 = hyp(d), l = l0 == 0 ? 1 : l0, w = lerp(34, 31, Double(i) / Double(n)), o = P2(d[1] / l * w, -d[0] / l * w); A.append(c[i] + o); B.append(c[i] - o) }
        let e = c[n - 1], a0 = atan2(A[n - 1][1] - e[1], A[n - 1][0] - e[0]); for i in 0..<18 { let a = a0 + PI * Double(i) / 17; A.append(e + P2(31 * cos(a), 31 * sin(a))) }; A += B.reversed(); return A }
    // MARK: 翻身
    struct LegSize { let root: P3, len: P2, bend: P3, w: P3, lie: P3, tuck: P3, up: P3, side: P3, limp: P3 }
    /// 四条腿：根在哪，上下两节多长，肘和膝朝哪边弯，各处多粗，爪子在每种样子里的位置
    static let LEGS = [
        LegSize(root: P3(430, 66, 12), len: P2(98, 96), bend: P3(0.7, 0.5, 0.2), w: P3(56, 38, 42), lie: P3(300, 96, 108), tuck: P3(408, 32, 162), up: P3(452, 44, 214), side: P3(392, -34, 150), limp: P3(424, 58, 176)),
        LegSize(root: P3(396, -66, 12), len: P2(98, 96), bend: P3(0.7, -0.5, 0.2), w: P3(56, 38, 41), lie: P3(190, -60, 140), tuck: P3(380, -36, 160), up: P3(424, -44, 208), side: P3(346, -78, 140), limp: P3(392, -60, 166)),
        LegSize(root: P3(684, 46, 8), len: P2(122, 112), bend: P3(-0.7, 0.6, 0.1), w: P3(96, 42, 45), lie: P3(522, 92, 92), tuck: P3(574, 44, 132), up: P3(650, 62, 220), side: P3(566, -26, 168), limp: P3(652, 128, 120)),
        LegSize(root: P3(684, -46, 8), len: P2(122, 112), bend: P3(-0.7, -0.6, 0.1), w: P3(96, 42, 45), lie: P3(600, -60, 100), tuck: P3(590, -46, 128), up: P3(632, -62, 214), side: P3(530, -84, 140), limp: P3(622, -128, 120))]
    /// 整只身子绕着自己的长轴滚。k 是此刻四条腿的三个点（画面 x、y 和深度），k0 是没翻时的
    struct Roll { static let half = 2.62 /* 仰着是滚了 150 度 */; let u: Double, b: Double; private(set) var k: [[P3]] = [], k0: [[P3]] = []
        init(_ v: V, _ t: Double) { u = v.flop; b = v.flopB; k = skel(v, t, u, b); k0 = skel(v, t, 0, 0) }
        func along(_ x: Double) -> Double { lerp(u, b, ease((x - 380) / 300)) }
        func drop(_ x: Double) -> Double { ease(along(x) * 1.7) }
        func gone(_ n: Int) -> Double { ease((n > 1 ? b : u) * 2.6) }
        func flat(_ b: Double) -> Curve { Roll.FLAT.map { P2($0[0], $0[1] - ($0[1] < 508 ? 3 * b : 0)) } }
        private static let FLAT: Curve = (0..<160).map { let a = 2 * PI * Double($0) / 160, c = cos(a), s = sin(a), n = 2.35, r = pow(pow(abs(c), n) + pow(abs(s), n), -1 / n); return P2(582 + 244 * r * c, min(654, 508 + (s < 0 ? 146 : 152) * r * s)) }
        private func bone(_ L: LegSize, _ c: P3) -> [P3] { let a = L.root, p = L.len[0], q = L.len[1], d = c - a, l0 = len(d), l = l0 == 0 ? 1 : l0, r = min(l, (p + q) * 0.985), u = d / l, k = (r * r + p * p - q * q) / (2 * r), h = max(0, p * p - k * k).squareRoot(), n = L.bend - u * (L.bend * u).sum(), m0 = len(n), m = m0 == 0 ? 1 : m0; return [a, a + u * k + n / m * h, a + u * r] }
        private func skel(_ v: V, _ t: Double, _ fore: Double, _ hindU: Double) -> [[P3]] {
            func along(_ x: Double) -> Double { lerp(fore, hindU, ease((x - 380) / 300)) }
            return (0..<4).map { n in let L = LEGS[n], hind = n > 1, u = clamp(hind ? hindU : fore, 0, 1.1), sd = L.root[1] > 0 ? 1.0 : -1.0, w = sin(t * 2.1 + (hind ? 1.6 : 0) + sd) * 5 * u + sin(t * 25 + (hind ? 2 : 0) + sd * 1.2) * 20 * v.jig * u
                func mix(_ a: P3, _ b: P3, _ k: Double) -> P3 { a + (b - a) * k }
                var p = mix(mix(L.lie, L.tuck, ease(u / 0.38)), L.up, ease((u - 0.62) / 0.38)); p = mix(p, mix(L.side, L.limp, ease((u - 0.5) * 2)), clamp(v.limp) * ease(u * 2.6))
                if hind { p[0] -= 96 * v.kick * u; p[2] -= 34 * max(0, v.kick) * u } else { let h = v.hug * ease((u - 0.6) / 0.35); p = P3(p[0] - 30 * h, p[1] * (1 - 0.25 * h), p[2] - 44 * h) } // 仰过来才抱得拢
                p[0] += w; return bone(L, p).map { q in let a = along(q[0]), turn = Roll.half * a, dx = lerp(64, 26, ease((q[0] - 380) / 300)) * ease(a * 1.7), c = cos(turn), s = sin(turn), Z = q[1] * c + q[2] * s, H = q[1] * s - q[2] * c; return P3(q[0] + dx, 512 + K * Z - H, Z + K * H) } } } // 撑着的胸口塌下来，身子躺平，往后出溜一点
        /// 一条腿的轮廓。腿朝观众伸过来、画面上很短时，根部收细，露出来的是爪子
        func line(_ k: [P3], _ n: Int) -> Curve {
            let hind = n > 1, w = LEGS[n].w, r = w[2], a = P2(k[0][0], k[0][1]), b = P2(k[1][0], k[1][1]), c = P2(k[2][0], k[2][1]), far = ease((hyp(c - a) - 20) / 110), wr = hind ? w[0] : lerp(22, w[0], far), we = hind ? w[1] : lerp(24, w[1], clamp(far * 3))
            func at(_ t: Double) -> P2 { let u = 1 - t; return a * (u * u) + b * (2 * u * t) + c * (t * t) }; var o = Curve(), B = Curve(), d = P2(0, -1); o.reserveCapacity(90); B.reserveCapacity(22)
            for i in 0..<22 { let t = Double(i) / 21 * 0.86, p = at(t), q = at(t + 0.02) - p, l = hyp(q); if l > 1e-3 { d = q / l }; let w = lerp(wr, we, ease(t * 1.15)), s = P2(-d[1] * w, d[0] * w); o.append(p + s); B.append(p - s) }
            func ang(_ q: P2) -> Double { atan2(q[1] - c[1], q[0] - c[0]) }; let g0 = ang(o[21]); var g1 = ang(B[21]); while g1 > g0 { g1 -= 2 * PI }; while g1 < g0 - 2 * PI { g1 += 2 * PI }
            for i in 0..<26 { let g = lerp(g0, g1, Double(i) / 25); o.append(P2(c[0] + r * cos(g), c[1] + r * 0.92 * sin(g))) }; o += B.reversed()
            if hind { let e = o[o.count - 1], s = atan2(e[1] - a[1], e[0] - a[0]); for i in 1...18 { let g = s - PI * Double(i) / 19; o.append(a + P2(w[0] * cos(g), w[0] * sin(g))) } }; return o } }
}
