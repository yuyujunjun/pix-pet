// 把一副骨架包成网格。没有“近侧/远侧”“朝左/朝右”的分支：谁挡谁由深度决定，花纹写在躯干自己的坐标里。对应 proxy.js 的 restOf 和 build
import Foundation

/// 体形参数。侧面看的轮廓不受 chest、waist、hip 影响；ink 是墨线粗细
enum Shape { static let chest = 0.74, waist = 0.72, hip = 0.78, neck = 0.82, thigh = 0.92, haunch = 6.0, front = 34.0, hind = 62.0, ink = 7.0 }
let UP = P3(0, 0, 1)
private let NT = 26
@inline(__always) private func mix(_ a: P3, _ b: P3, _ t: Double) -> P3 { a + (b - a) * t }
@inline(__always) func up3(_ a: P2) -> P3 { P3(a[0], a[1], 0) }
private func bez(_ a: P3, _ b: P3, _ c: P3, _ d: P3, _ t: Double) -> P3 { let x = mix(a, b, t), y = mix(b, c, t), z = mix(c, d, t); return mix(mix(x, y, t), mix(y, z, t), t) }
private func bez(_ a: P2, _ b: P2, _ c: P2, _ t: Double) -> P2 { L2(L2(a, b, t), L2(b, c, t), t) }
/// 绕身子长轴 T 滚 a：正的是背往里、肚皮朝自己右边翻上来
private func spin(_ U: P3, _ T: P3, _ a: Double) -> P3 { a == 0 ? U : U * cos(a) - cross(U, T) * sin(a) }

/// 炸毛：尾巴一圈粗一圈细，粗到平常的两倍；背上一溜毛立起来。皮肤抽动：一道小鼓包从肩往后跑。站着和趴着用同一组数
private let TUFT = [-0.35, 0.1, 1, 0.35]
private func tailHair(_ k: Double, _ i: Int, _ n: Int) -> Double { k > 0 ? 1 + k * (0.62 * sin(PI * min(1, 0.16 + 0.8 * Double(i) / Double(n))) + TUFT[i % 4] * 0.3) : 1 }
private func backHair(_ v: V, _ i: Int, _ n: Int) -> Double { let k = clamp(v.puff), r = v.rip > 0 && v.rip < 1; if k == 0 && !r { return 0 }; let u = Double(i) / Double(n)
    return (r ? 20 * exp(-sq((u - lerp(0.12, 0.85, v.rip)) / 0.085)) * sin(PI * v.rip) : 0) + (k > 0 ? k * ease((u - 0.24) / 0.12) * ease((1.02 - u) / 0.12) * (12 + 15 * TUFT[i % 4]) : 0) }
/// 肩胛：身子放低时，撑着的那条前腿从肩底下过，肩胛就顶起来一下。站直了看不出
private func blade(_ p: Pose) -> Double { let d = cos(p.v.yawC) > 0 ? 1.0 : -1.0; func one(_ q: FootAt) -> Double { exp(-sq(d * (q.x - p.chest[0]) / 48)) * (q.lock ? 1 : clamp(1 - q.h / 24)) }
    return 24 * clamp((250 - p.chest[2]) / 22) * (1 - clamp(p.v.w)) * (1 - clamp(p.v.sit)) * (1 - clamp(p.v.lay)) * max(one(p.legs[0].foot), one(p.legs[1].foot)) }

/// 睡姿目标。前身、后身各有自己的进度；每个部件一层固定的深度，所以谁盖住谁和原稿一样
final class Rest {
    let S: Rest3.Shapes, F: Rest3.Roll?, m: Double, off: Double, offH: Double, oy: Double, D: Double, nearLeft: Bool, wf: Double, wr: Double, f: Double, fB: Double, head: P2
    var body: RestPart, tail: RestPart, neck: RestPart
    private let wb: Double, own: [Double], tuck: Double, tailFore: Double, up: Double, up0: Double, ring: Double, lie: Rest3.Edge, bend: Rest3.Bend?, free: [Double], sk: Double
    @exclusivity(unchecked) private var old: Outline?

    init?(_ p: Pose) {
        let v = p.v, w = clamp(v.w), sit = clamp(v.sit), f = clamp(v.flop, 0, 1.1); if w <= 0 && sit <= 0 { return nil }
        let wf = w * w * (3 - 2 * w) * w, wb = 1 - pow(1 - w, 3) * (1 + 2 * w), fB = clamp(v.flopB, 0, 1.1), F = max(f, fB) > 0.001 ? Rest3.Roll(v, p.t) : nil, sk = sit / (sit + w), tf = clamp(v.tailF), tuck = clamp(v.tuck), R0 = Rest3.head(v.h, p.b)
        head = F != nil ? P2(lerp(R0[0], 292, clamp(v.flopH)), lerp(R0[1], 470, clamp(v.flopH))) : R0
        var S = Rest3.shapes(v.h, p.b); lie = S.torso
        Rest3.sit(&S, sk); if tf > 0 { Rest3.tail(&S, Rest3.floorTail(v, p.t), tf) }; if tuck > 0 { Rest3.tuck(&S, tuck) }; if let F { Rest3.roll(&S, F, p.b) }; if let c = p.rep.scr { Rest3.scratch(&S, c.a) }
        let m = w > 0 ? p.rf.m : cos(v.yawC) > 0 ? -1 : 1, off = m * p.rf.x - 480, offH = lerp(off, m * p.pelv[0] - 621, sk)
        if p.deck[1] - p.deck[0] < 1e5 { Rest3.drape(&S, m > 0 ? p.deck - off : P2(-p.deck[1] - off, -p.deck[0] - off), tf) }
        bend = w > 0 ? Rest3.Bend(v) : nil; bend?.apply(&S); ring = clamp(v.ring) * w; Rest3.curl(&S, ring)
        if v.puff > 0 { let n = S.tail.A.count - 1; for i in 0...n { let k = (1 + tailHair(clamp(v.puff), i, n)) / 2, a = S.tail.A[i], b = S.tail.B[i]; S.tail.A[i] = b + (a - b) * k; S.tail.B[i] = a + (b - a) * k } }
        let twitch = v.rip > 0 && v.rip < 1; if v.puff > 0 || twitch { let n = S.torso.A.count - 1; for i in 0...n { let a = S.torso.A[i][1], b = S.torso.B[i][1], h = backHair(v, i, n); if a < b { S.torso.A[i][1] -= h }; if b < a { S.torso.B[i][1] -= h } } }
        // 前爪和同侧后脚各占各的地方：后脚的脚尖伸到前爪跟前就停，多出来的往胯那边收
        let wR = min(1, wb + sit), free = p.legs.map { clamp($0.foot.free) }; var dn = 0.0
        for q in 0..<2 { let hind = q + 2, leg = (m > 0) == (q == 0) ? 0 : 1, L = p.legs[leg], c = L.foot; if wR < 0.05 || (q == 1 && sk < 0.05) { continue }
            let lean = 42 * max(0, m * (L.J[0][0] - c.x) / max(60, L.J[0][2]) - 0.43) /* 前臂往后斜，占的地方也往后 */, g = wf * (1 - free[leg]), e = S.leg[q], h = S.leg[hind]; var low = -1e9, edge = -1e9, tip = 1e9
            for r in e.A { low = max(low, r[1]) }; for r in e.B { low = max(low, r[1]) }; low -= 60; for r in e.A where r[1] > low { edge = max(edge, r[0]) }; for r in e.B where r[1] > low { edge = max(edge, r[0]) }; for r in h.A { tip = min(tip, r[0]) }; for r in h.B { tip = min(tip, r[0]) }
            let x = lerp(m * c.x + 61 + lean, edge + off, g), on = (1 - ease((c.h - 20) / 70)) * (1 - free[leg]), need = (x + 10 - offH - tip) * (1 - clamp(5 * v.flop)) /* 翻起来的脚不在地上 */ * (1 - clamp(v.ring)) /* 团着时脚都在头和尾巴底下 */, d = max(dn * sk, on * max(0, need) * ease((wR - 0.05) / 0.4)); if d < 0.01 { continue }; dn = d
            func go(_ r: P2) -> P2 { let u = clamp((tip + 130 - r[0]) / 130); return P2(r[0] + d * u * u * (3 - 2 * u), r[1]) }; S.leg[hind] = h.map(go); S.paw[hind][0] = go(P2(S.paw[hind][0], 0))[0] }
        let lifted = wf * max(free[0], free[1]); if lifted > 0 { S.torso = S.torso.map { P2($0[0], $0[1] - 74 * lifted * sq(clamp((450 - $0[0]) / 170)) * clamp(($0[1] - 480) / 160)) } } // 前腿抬走了：胸口底下露出来的前角是圆的
        let z = lerp(v.z, p.rf.z, 1 - sk), oy = K * (z - 26), D = z + 70, r = clamp(v.ring)
        (self.F, self.m, self.off, self.offH, self.oy, self.D, self.nearLeft, self.wf, self.wb, self.wr, self.f, self.fB) = (F, m, off, offH, oy, D, m > 0, wf, wb, wR, f, fB); self.free = free; self.tuck = tuck; self.sk = sk; self.S = S
        own = [170, 125, lerp(60, 150, sk), -60]; tailFore = v.ring > 0 ? v.ring : 0; up = max(30 * clamp(v.puff), twitch ? 20 : 0); up0 = lie.A[33][1] < lie.B[33][1] ? 1 : -1; old = Coat.real ? nil : Outline(Rest3.saddle(v.h, p.b))
        body = RestPart(kind: .body, A: S.torso.A, B: S.torso.B, m: m, off: off, oy: oy, full: wf == 1 && wb == 1, d: D, th: F.map { lerp(20, 120, $0.drop(560)) } ?? 20, g: 0)
        tail = RestPart(kind: .tail, A: S.tail.A, B: S.tail.B, m: m, off: offH, oy: oy, full: wR == 1, d: D - 160, th: 14, g: ease((wR - 0.6) / 0.4), soft: r) // 团着时尾根不描线，尖就是尖
        neck = RestPart(kind: .neck, A: S.neck.A, B: S.neck.B, m: m, off: off, oy: oy, full: wf == 1, d: D + 85, th: 8, g: wf, w: 0) // 藏在头和胸里，不描
    }
    /// 这条腿是近前、远前、近后还是远后
    func slot(_ f: Int) -> Int { (f & 1 == 0) == nearLeft ? f & 2 : (f & 2) + 1 }
    func leg(_ f: Int) -> RestPart {
        let q = slot(f), fr = f < 2, g = (fr ? wf : wr) * (1 - free[f]); func far(_ a: P3, _ b: P3) -> Double { P2.len(P2(a[0] - b[0], a[1] - b[1])) }
        var o = RestPart(kind: .leg, A: S.leg[q].A, B: S.leg[q].B, m: m, off: fr ? off : offH, oy: oy, full: g == 1, d: D + (F != nil ? 0 : own[q]), th: fr ? 14 : 18, g: g, w: fr ? 1 : 6.0 / 7, leg: q, paw: S.paw[q]); o.pelt = Coat.real && f == 3; o.fold = fr ? tuck : 0 // 揣手时里侧那条边只描末梢一段
        if let F { let k = F.k[q]; if fr { o.soft = F.gone(q); o.bare = lerp(0.12, 0.2, ease((far(k[2], k[0]) - 45) / 70)) } /* 前腿根部不描线，和胸毛连成一片 */ else if q == 2 { o.shin = 1 - ease((far(k[2], k[1]) - 45) / 45) } } // 后腿折回来、小腿叠在大腿上：叠着的那截不描
        return o }
    @inline(__always) func gBody(_ X: Double) -> Double { wf == wb ? wf : lerp(wf, wb, ease((X - 330) / 380)) }
    /// 沿部件走到 u 处，比这一层的深度再靠前多少
    func deep(_ R: RestPart, _ u: Double) -> Double {
        if R.kind == .leg, let F { let q = R.leg, k = F.gone(q), z = F.k[q], a = clamp((u - 0.15) / 0.7); return lerp(own[q], 34 + lerp(lerp(z[0][2], z[1][2], a), lerp(z[1][2], z[2][2], a), a), k) } // 翻身：腿上每一处的深浅就是它转到的地方
        if R.kind == .tail && tailFore > 0 { return 1060 * ease(tailFore * 2 - 0.8) * lerp(ease((u - 0.04) / 0.1), 1, ease(tailFore * 5 - 4)) } // 团成圆时尾巴整条在腿和脸前面；尾根压在臀的黑毛上
        return 0 }
    private func top(_ x: Double, _ y: Double, _ g: Double, _ isLeft: Bool) -> Double { func one(_ y: Double) -> Double { old == nil ? Coat.lain(isLeft, x, y) : g >= 1 ? old!.rough(x, y) : old!.exact(x, y) }; let a = one(y); return up > 0 ? max(a, one(y + up)) : a } // 毛炸起来，黑斑跟着长到毛尖
    /// 身上这一点离黑白分界多远。i 第几圈，sn 在圈上哪里
    func coat(_ x0: Double, _ y0: Double, _ g: Double, _ i: Int, _ sn: Double) -> Double {
        let far = g < 1 ? 420 * (1 - g) * ease((x0 - 590) / 90) * ease((y0 - 520) / 70) : 0; var x = x0, y = y0 // 途中臀后底部一直是黑的，大腿下缘不露白缝
        if let F { // 翻身：每一点先转回趴着时的地方，再看那里是黑是白。转过了肚皮就是另一侧
            let a = lie.A[i], b = lie.B[i], X = (a[0] + b[0]) / 2, al = F.along(X), z = asin(clamp(up0 * sn, -1, 1)) + Rest3.Roll.half * al, q = (1 + up0 * sin(z)) / 2, px = a[0] + (b[0] - a[0]) * q, py = a[1] + (b[1] - a[1]) * q, e5 = ease(al * 5)
            let front = px - 560 + 140 * (1 - e5) - (44 + 1.3 * max(0, py - 500)) * e5 // 黑斑的前缘翻多少就斜着往大腿后面收多少，膝弯里不剩一块方的
            let rump = lerp(650, 735, ease(al * 2 - 1)), belly = 140 * (abs(z - PI / 2) - (z > PI / 2 ? e5 : ease(al * 1.6 - 0.4)) * lerp(0.95, -0.2, ease((X - rump) / 70))) // 肚皮正中、两腿之间是白的：翻过来才看得见
            return min(top(px, py, g, z > PI / 2 ? !nearLeft : nearLeft), front, belly) + far }
        if ring > 0 { let a = lie.A[i], q = a + (lie.B[i] - a) * ((1 + sn) / 2); x = q[0]; y = q[1] } /* 团着：花纹跟着身上那一处走 */ else if let bend { let q = bend.undo(x, y); x = q[0]; y = q[1] } // 花纹长在身子上：先把压的还原
        return top(x, y, g, nearLeft) + far }
}
private extension P2 { static func len(_ p: P2) -> Double { (p * p).sum().squareRoot() } }

/// 头摆在哪、朝哪。down 躺下几成，lean 歪头
struct HeadAt { var at: P3, turn: Double, pitch: Double, lean = 0.0, down = 0.0 }
private let FACE = 631.0 // 鼻吻最前面比头心靠前多少（头的提前量、前半深、口鼻）
/// 肉垫：每行 [沿爪子, 横着, 两条半轴]，第一块是掌垫。PADS 翻肚皮时四只爪子，PADF 抬起的前爪翻给人看
private let PADS: [SIMD4<Double>] = [SIMD4(0, 5, 18, 14), SIMD4(-20, -16, 7, 8), SIMD4(0, -23, 7, 8), SIMD4(20, -16, 7, 8)], PADF: [SIMD4<Double>] = [SIMD4(4, 0, 15, 19), SIMD4(-26, -23, 9, 8), SIMD4(-36, 0, 9, 8), SIMD4(-26, 23, 9, 8)]
private func pop(_ x: Double) -> Double { let u = ease(x); return u < 0.5 ? 0 : 0.5 + u / 2 } // 要么不画，要么差不多就是正常大小，不散成小点
/// 两条半轴投影以后最窄处不小于 w：按椭圆自己的长短轴加厚
private func plump(_ x: P2, _ y: P2, _ w: Double) -> (P2, P2) { let p = x[0] * x[0] + y[0] * y[0], q = x[0] * x[1] + y[0] * y[1], r = x[1] * x[1] + y[1] * y[1], t = atan2(2 * q, p - r) / 2, h = (sq(p - r) / 4 + q * q).squareRoot(); func l(_ z: Double) -> Double { max(w, max(0, (p + r) / 2 + z).squareRoot()) }; let u = l(h), v = l(-h); return (P2(cos(t) * u, sin(t) * u), P2(-sin(t) * v, cos(t) * v)) }
private struct PawFrame { var a: Double, big: Double, pc: P3, Fp: P3, Upp: P3, S: P3, lifted: Double, flop: Double, front: Bool, face: Double, n0: Int }

extension CatMesh {
    /// 每帧调用：骨架进，顶点出。plan 只用来问尾巴各段稍早一点的朝向
    public func build(_ p: Pose, _ plan: Plan) { build(p) { plan.trail(p, $0) } }
    func build(_ p: Pose, trail: (Double) -> Double) { shape(p, trail); if building { shape(p, trail) } } // 头一回先按站姿建连接关系，再照常算一遍

    private func shape(_ p: Pose, _ trail: (Double) -> Double) {
        reset(); let v = p.v, rest = Rest(p), first = building; self.rest = rest
        let facing = sq(sin(v.yawP)) /* 胯正对观众时臀部压扁放宽，不在两耳之间鼓成一个尖包 */, lift = UP * (RIG.up * sq(cos(v.yawC))), c = p.chest + lift, g = p.mid + lift, q = p.pelv + lift, br = p.b * 2
        part(); R = rest?.tail
        if R != nil && R!.full && !first { limb(NT) { _ in Ring(c: P3(), U: P3(), a: 0, b: 0) } } else { tail(p, rest, trail) }

        // 躯干：与母版同一条脊柱、同样的粗细；花纹坐标 =（沿脊柱, 离脊柱）
        func along(_ u: Double) -> P3 { mix(mix(c, g, u), mix(g, q, u), u) }
        let L = 2 * (RIG.half - v.cmp), twist = abs(v.yawC - v.yawP), bl = blade(p), axis = unit(c - q); var spine = 0.0; for i in 1...6 { spine += len(along(Double(i - 1) / 6) - along(Double(i) / 6)) }
        /* 体积不变：半径平方乘脊柱长是定数。胸胯拧着的时候两头连线本来就短，不算收缩；坐下趴下是另一套轮廓 */
        let fat = 1 + (clamp((2 * RIG.half / max(spine, 1)).squareRoot(), 0.94, 1.22) - 1) * (1 - ease(twist / 0.6)) * (1 - ease(v.w * 3)) * (1 - ease(v.sit * 3)) * (1 - ease(v.flop * 3)); torso = part(); R = rest?.body
        limb(48, seg: 72, coat: true) { u in let k = 2 * u * (1 - u), n = (1 - u) * (1 - u), thick = lerp(fat, 1, ease((u - 0.15) / 0.8)) /* 胸和肚子变厚，臀不变 */, r = (RIG.rC * n + RIG.rM * k + RIG.rP * u * u) * thick + br * k * 2 - Shape.ink, s = Shape.chest * n + Shape.waist * k + Shape.hip * u * u
            return Ring(c: mix(along(u), g, k * 0.35) + UP * (-14 * facing * u), U: spin(up3(left(lerp(v.yawC, v.yawP, u))), axis, lerp(v.turnC, v.turnP, ease(u * 1.2 - 0.1))), a: r * s * (1 + 0.12 * facing * u), b: r * (1 - 0.1 * facing * u), h: backHair(v, Int(jsRound(u * 47)), 47) + bl * exp(-sq((u - 0.23) / 0.1)), su: u * L - 0.8 * L, sg: thick) }
        // 颈：从胸到头，白。颈和躯干共用部件号，两者之间不描线
        let ms = clamp(-1.6 * cos(v.yawC), -1, 1); neck = part(); R = rest?.neck
        do { let h = P3(p.head[0] - ms * v.hdx, p.head[1], p.head[2] + v.hdy), F = up3(left(v.yawC)); limb(7) { u in Ring(c: mix(c, h, u * 0.8), U: F, a: (RIG.rN - 9 - u * 18) * Shape.neck, b: RIG.rN - 9 - u * 18) } } // 头挪开时脖子跟着头走，不留在原处

        /* 附加的头位（前、上）和歪头。朝向换边时从零经过，不会甩到另一侧 */
        var hp = HeadAt(at: p.head, turn: p.turn, pitch: p.pitch + p.hgaze)
        if let rest, rest.wf > 0 { let wf = rest.wf, y = rest.head[1] + rest.oy, Z = (rest.D + 260 + K * (y - G)) / (1 + K * K); hp.down = wf; hp.at = mix(p.head, P3(rest.m * (rest.head[0] + rest.off), Z, G + K * Z - y), wf); hp.turn = p.turn * (1 - wf * (1 - clamp(2 * v.h))); hp.pitch = p.pitch * (1 - wf) + p.hgaze; hp.at[2] -= wf * (6 * v.nod - 8 * p.at.head) } // 睡姿里头和它的墨线都在前腿前面
        if v.hdx != 0 || v.hdy != 0 || v.roll != 0 || v.flop != 0 { hp.lean = ms * (v.roll - 72 * v.flopH); hp.at[0] -= ms * v.hdx; hp.at[2] += v.hdy }

        // 四条腿：同一段代码，不分近远
        let xing: (left: Bool, z: Double) = { // 急转弯时两只前脚会在地上交叉：近侧的整条腿往前补到完全盖住远侧的。本来就分得开时补 0
            let s = left(v.yawC)[1], A = p.legs[0].foot, B = p.legs[1].foot, n = s > 0 ? A : B, o = s > 0 ? B : A, w = ((n.x - o.x) * (n.x - o.x) + sq(K * (n.z - o.z) - n.h + o.h)).squareRoot()
            return (s > 0, max(0, 106 - (n.z + K * n.h) + (o.z + K * o.h)) * ease(abs(s) * 12) * ease((125 - w) / 30) * (1 - max(clamp(n.free), clamp(o.free))) * (1 - clamp(v.w * 3))) }()
        for f in 0..<4 { let from = idx + 1; leg(p, f, rest, hp, xing.z != 0 && f == (xing.left ? 0 : 1) ? xing.z : 0); if first { legs[f] = from..<(idx + 1) } }
        nearLeft = rest?.nearLeft
        scratch(p, rest); R = nil; head.add(self, p, hp); finish() }

    private func tail(_ p: Pose, _ rest: Rest?, _ trail: (Double) -> Double) {
        let v = p.v, t = p.t, st = v.still, step = 335.0 / Double(NT - 1), sway = lerp(sin(t * 2.4) * 24, sin(t * 1.1) * 5, st) + 230 * v.loom * v.lash * sin(t * 9) /* 正对着你扒玻璃：左右甩，从身子两边露出来 */; var bk = 92.0, sd = 0.0, ht = p.pelv[2] + 34; let low = 30 - max(0, p.off) // 离了地，尾巴能垂到脚下那条线以下
        withUnsafeTemporaryAllocation(of: Ring.self, capacity: NT) { F in
            for i in 0..<NT { let u = Double(i) / Double(NT - 1), k1 = min(p.tl[i], 1), k2 = max(0, p.tl[i] - 1); var az = 0.0
                var a = lerp(0.3, -0.1, k1) - 0.75 * k2 + (lerp(3, -2, k1) + 1.1 * k2) * u + lerp(sin(t * 2.2 - u * 2) * 0.13, sin(t * 1.1 - u * 2) * 0.03, st) * u * p.tb /* 听大脑的时候尾巴自己不晃，只留一点呼吸感 */; a += v.lash * sin(t * 11 - u * 1.7) * 0.95 * u; if v.tip != 0 { a += v.tip * sin(t * 8 - u * 2) * 1.7 * pow(u, 5) }
                if let l = p.lain { a = lerp(a, l.a[i], l.k); az = l.z[i] * l.k }
                if i > 0 { bk += cos(a) * cos(az) * (1 - 0.62 * v.tailIn) * step; sd += cos(a) * sin(az) * step; ht -= sin(a) * step }
                let ya = trail(0.18 * u), S = left(ya), xy = P2(p.pelv[0], p.pelv[1]) - fwd(ya) * bk + S * (sway * u * p.tb + sd); var c = P3(xy[0], xy[1], low + (sq(ht - low) + 60).squareRoot() * 0.5 + (ht - low) * 0.5), r = lerp(31.5, 27.5, u); if let l = p.lain { c[2] = lerp(c[2], ht, l.k) }
                if let q = rest?.tail { let d = q.A[9 + i] - q.B[9 + i]; r = lerp(r, min(34, (d * d).sum().squareRoot() / 2), rest!.wr) }
                r *= tailHair(clamp(v.puff), i, NT - 1); F.initializeElement(at: i, to: Ring(c: c, U: up3(S), a: r, b: r, k: 99)) }
            if let rest, rest.wr > 0 { let q = rest.tail // 站着的尾巴和坐、趴的尾巴之间也按转角过渡，长度不缩
                let s = Rest3.swing(F.map { P2($0.c[0], G + K * $0.c[1] - $0.c[2]) }, (0..<NT).map { let w = (q.A[9 + $0] + q.B[9 + $0]) / 2; return P2(q.m * (w[0] + q.off), w[1] + q.oy) }, rest.wr).p
                for i in 0..<NT { let c = F[i].c, d = lerp(c[1] + K * c[2], q.d, rest.wr), Z = (d + K * (s[i][1] - G)) / (1 + K * K); F[i].c = P3(s[i][0], Z, G + K * Z - s[i][1]) } }
            limb(NT) { F[Int(jsRound($0 * Double(NT - 1)))] } } }

    private func leg(_ p: Pose, _ f: Int, _ rest: Rest?, _ hp: HeadAt, _ over: Double) {
        let v = p.v, l = p.legs[f], ft = l.foot, front = f < 2, first = building; part(); R = rest?.leg(f)
        let rolled = ease(v.lay * (abs(front ? v.turnC : v.turnP) - 0.4) / 0.6) /* 侧躺：肚皮朝观众，四条腿都在身子前面，没有远近 */, turned = front ? 0 : 210 * rolled /* 前腿不推：手臂在下巴后面，只有爪子稍微浮出胸口 */
        let y = front ? v.yawC : v.yawP, Fw = up3(fwd(y)), S = up3(left(y)), sd = f & 1 == 0 ? 1.0 : -1.0, a = clamp(ft.free), big = 1 + 0.16 * v.loom * a /* 抬起来的爪子和脸一起凑近 */, shade = max(0, -sd * S[1]) * (front ? 0.8 : 1) * (1 - ease(a / 0.4)) * (1 - rolled) /* 抬到脸前之前暗色就退完，和胸口的白毛接得上 */ // 暗部只取决于这条腿在身体哪一侧、那一侧离观众多远
        let pc = P3(ft.x, ft.z, ft.h + (front ? 40 : 37)), tau = a != 0 ? ft.rot : ft.lock ? 0 : -0.5 * sin(PI * ft.p) * (1 - 1.7 * ft.p) - 0.75 * ft.toe * (1 - a), Fp = ft.fr?.0 ?? Fw * cos(tau) + UP * sin(tau), Upp = ft.fr?.1 ?? Fw * -sin(tau) + UP * cos(tau), Sp = ft.fr != nil ? cross(Fp, Upp) : S
        /* 转身时胯先转过去、后脚还踩在身体另一侧：整条腿按所在的一侧排前后，不钻到肚子和另一条腿后面。脚在自己这侧时为 0 */
        let own = front ? 1 : sd * ((ft.x - p.pelv[0]) * S[0] + (ft.z - p.pelv[1]) * S[1]), side = clamp(sd * S[1] * 1.6), layer = front ? 0 : 300 * clamp(sd * S[1] * 1.6, -1, 1) * ease((34 - own) / 44) * (1 - a) * (1 - clamp(v.w * 4)) * (1 - clamp(v.sit * 4)) + 170 * clamp(v.lay) * side // 趴低了，近侧后脚从大腿和肚子前面露出来
        let hip = l.A + S * (sd * Shape.haunch), E = l.J[0], c0 = front ? l.A : hip, c1 = front ? mix(mix(l.A, pc, 0.5), E, 0.62) : mix(mix(l.A, l.J[1], 0.5), E, 0.7), c2 = front ? mix(pc + Fw * -5 + UP * 26, mix(pc, E, 0.3), a) : mix(pc, l.J[1], 0.85), c3 = pc + Fw * (front ? -4 : -14 + 20 * clamp(v.lay))
        func curve(_ u: Double) -> P3 { bez(c0, c1, c2, c3, u) }
        func wide(_ u: Double) -> Double { let fl = 9 * ease((u - 0.72) / 0.28); if front { return lerp(62, 37, ease(u * 1.05)) - 3.5 + fl }; return lerp(98, 34, ease(u * 1.12)) - 3.5 + fl + (v.lay > 0 ? lerp(38, 20, clamp(ft.over)) * clamp(v.lay) * sin(PI * clamp((u - 0.2) / 0.8)) : 0) } // 趴实了，大腿压扁摊到脚跟，底下不留缝；垂着的腿没压着，不摊
        /* 肩在头后面，前臂在脸前面：离脸的轮廓有多远。第三个数 1 正好在脸的轮廓上，大于 1 在外面 */
        let tip = hp.lean * PI / 180, ct = cos(tip), st = sin(tip); func off(_ e: P3) -> (y: Double, r: Double) { let x = e[0] - hp.at[0], y = K * (e[1] - hp.at[1]) - e[2] + hp.at[2]; return (y, (sq((x * ct + y * st) / 184) + sq((y * ct - x * st) / 128)).squareRoot()) }
        let fold = front && a != 0 ? ease(ft.fold * 1.6) : 0, wrist = pc + Fw * -4, oE = off(E), oP = off(pc), wfR = rest?.wf ?? 0, on = clamp(ft.on) * (1 - wfR) * ease((1.6 - oE.r) / 0.25), top = l.A + UP * (-128 * ease(a * 2.5) * max(0, 1.27 - off(l.A).r))
        func arm(_ u: Double, _ top: P3) -> P3 { func at(_ z: Double) -> P3 { z < 0.5 ? mix(top, E, 2 * z) : mix(E, wrist, 2 * z - 1) }; let h = min(0.13, u, 1 - u); return mix(at(u - h), at(u + h), 0.5) } // 弯着的手臂：上臂和小臂是一条线，肘是圆的
        let farA = front && (f == 0) == (cos(v.yawC) > 0), rise = front ? (farA ? 125 : 170) * max(farA ? wfR * clamp(p.legs[1 - f].foot.free) : wfR, pow(sin(v.yawC), 4)) * a : 0 // 远侧那条：近侧爪还踩着，就留在它后面。 趴着、或胸口朝着观众时，抬起的手臂整条在身子前面，上臂的线一直接到肩
        let root = p.chest + Fw * 10 + UP * -120; func reach(_ u: Double) -> P3 { let m = mix(mix(root, wrist, 0.5), E, 0.35); return mix(mix(root, m, u), mix(m, wrist, u), u) } // 远侧的小臂：根钉在胸口正中，肘只管弯多少
        let joint = l.lay, k1 = l.J[0], k2 = front ? l.W : l.J[1]
        func walk(_ u: Double) -> P3 { func at(_ z: Double) -> P3 { let z = clamp(z) * 3, i = min(2, Int(z)), k = z - Double(i); return i == 0 ? mix(c0, k1, k) : i == 1 ? mix(k1, k2, k) : mix(k2, pc, k) }; let h = min(0.2, u, 1 - u); return (at(u - h) + at(u - h / 2) + at(u) + at(u + h / 2) + at(u + h)) / 5 }
        let hid = front ? 1 - clamp(v.lay) * ease(-((ft.x - p.chest[0]) * Fw[0] + (ft.z - p.chest[1]) * Fw[1]) / 40) * (1 - rolled) : 1 // 趴着、爪子收在胸口底下：上臂整个在胸里，不画它的线
        // 抬起的前爪：肘、前臂和爪同一层，整条在脸前面，下巴线切不断它；上臂从下巴后面接到肩
        let ahead = hp.at[1] - pc[1] + K * (hp.at[2] - pc[2]) + FACE + 70 + (farA ? 120 * clamp(v.fk) : 60) /* 爪子整个停在鼻吻前面一点；两只爪再分先后 */, down = front && rest != nil ? wfR * ease((92 - pc[2]) / 40) * max(ease((oP.r - 1) / 0.14), ease((68 - pc[2]) / 18)) : 0 /* 趴着、爪子离开脸了，或已经踩到地上：手臂在头底下 */
        let under = max(down, farA ? ease((oP.y - lerp(175, 130, wfR)) / lerp(35, 60, wfR)) : 0) /* 远侧爪在下巴以下：挡不着脸，就留在近侧腿后面 */, a6 = ease(a * 6), lifted = front ? rise * under + ahead * (1 - down) * max(farA ? ease((a - 0.35) / 0.3) * (1 - under) : ease(a * 2.5), a != 0 ? ease((1.4 - oP.r) / 0.2) * a6 : 0) : layer
        let fore = front && rest == nil ? 70 * side * ease((ft.h - 42) / 50) * (1 - a) : 0 // 跑着收起的近侧前腿：整条略微前移，不陷进胸里断了线，又还在下巴后面
        let sight = P3(0, 1, K), stem = front ? Shape.front : Shape.hind // 大腿根沿视线朝观众推一点：不改变屏幕位置，只让腿的圆弧完整地露在躯干前面
        limb(20, shade: shade, cap1: 4) { u in
            var c = curve(u); if fold > 0 { c = mix(c, arm(u / 2, l.A), fold) }; if joint != 0 { c = mix(c, walk(u), joint) }; let w = lerp(wide(u), lerp(58.5, 44, u), fold), e = ease(u * 1.35), z = layer + rise + fore + turned + over * ease((u - 0.22) / 0.45)
            return Ring(c: c + sight * (stem * (1 - ease(u * 1.25))), U: S, a: w * (front ? 0.92 : lerp(Shape.thigh, 1, ease(u * 1.4))), b: w, d: front ? 64 * ease((u - 0.02) / 0.36) - 52 * (1 - a) * e : 20 * (1 - e), w: front ? max(ease((u - 0.03 - 0.1 * joint) / 0.3) * hid, farA ? rolled : 0) : 1, z: z, hu: Coat.real && f == 3 ? u : nil) } // 上臂留在脸后面：下巴的线一直接到小臂
        if front && ((a != 0 && joint == 0) || !gone()) {
            /* 伸直的手臂没有肘：脸前那一截从手臂露在脸外最多的地方开始（各处按露出多少加权，不跳）。爪子抹到脸上、肘也缩在脸里时，整条手臂从下巴底下连到爪子 */
            var s0 = 0.0, sw = 0.0; for i in 0...8 { let u = Double(i) * 0.075, w = exp(14 * min(off(curve(u)).r, 1.4)); s0 += u * w; sw += w }; s0 /= sw; let from = 0.5 * (1 - on)
            limb(14, cap: 6, seg: 28, shade: shade, cap0: lerp(4, 44, fold), cap1: 4) { u in let s = lerp(s0, 1, u), r = lerp(wide(s), lerp(44, 34.5, u), fold); return Ring(c: mix(curve(s), farA ? reach(u) : arm(lerp(from, 1, u), top), fold), U: S, a: r * lerp(0.92, 1, fold), b: r, w: lerp(ease(u / 0.1), farA ? ease((u - 0.08) / 0.15) : 1, fold) /* 远侧的小臂从胸口的白毛里伸出来：根收在胸里，不描边 */, z: lifted) } }
        let pz = lifted + fore + over + (front ? 55 * rolled : turned), n0 = n; z = pz; ball(pc + Fp * 7, Fp, Sp, Upp, ((front ? lerp(64, 52, a) : 66) - 3.5) * big, ((front ? 55 : 53) - 3.5) * big, ((front ? 41 : 38) - 3.5) * big, ft.fr != nil ? -1e9 : ft.h - 20 * ft.toe + 2, shade, 8); z = 0
        let flop = rest?.f ?? 0, face = -(Upp[1] + K * Upp[2]) / (1 + K * K).squareRoot() /* 爪心朝观众多少：1 正对，0 侧着，负的背过去 */, bare = 1 - ease(max(7 * flop, 7 * (rest != nil ? clamp(v.tuck) : 0), a > 0 ? 2.4 * v.pad * a * ease((face - 0.08) / 0.2) : 0))
        pads(p, f, rest, PawFrame(a: a, big: big, pc: pc, Fp: Fp, Upp: Upp, S: S, lifted: lifted, flop: flop, front: front, face: face, n0: n0))
        let line = first ? 2.6 : bare < 0.4 ? 0 : 2.6 * bare; R = nil; if !front { return }
        for j in [-1.0, 1.0] where line != 0 || !gone() { // 趾线贴在爪面上，整体向观众那侧滑一点，侧面也看得见
            let dir = y + 0.86 * (PI / 2 - y), up = rest != nil ? wfR * a * clamp(sin(ft.rot)) : 0 // 趴着把爪子竖起来搭在脸上：趾线顺着爪子，从爪尖往下
            limb(8, cap: 4, seg: 12, push: -300) { u in let e = lerp(lerp(-0.42, 0.5, u), j * 0.34, up), az = lerp(dir + j * 0.3 * (1 + 0.35 * sin(PI * u)), y + lerp(0.12, 0.62, u) * (PI / 2 - y), up), w = fwd(az), ef = w[0] * Fw[0] + w[1] * Fw[1], es = w[0] * S[0] + w[1] * S[1], ce = cos(e)
                var s = pc + Fp * 7 + Fp * (lerp(61, 49, a) * ce * ef) + S * (52 * ce * es) + Upp * (38 * sin(e)); if ft.fr != nil { let e = lerp(0.12, 0.95, u); s = pc + Fp * (7 + 61 * cos(e)) + Upp * (38 * sin(e)) + Sp * (52 * cos(e) * j * 0.34) }
                if let rest { let wf = rest.wf * (1 - a), n = rest.slot(f), i = n * 6 + (j * rest.m > 0 ? 0 : 3), t = bez(rest.S.toe[i], rest.S.toe[i + 1], rest.S.toe[i + 2], u), Y = t[1] + rest.oy, Z = (rest.D + (n == 0 ? 200 : 155) + K * (Y - G)) / (1 + K * K); s = mix(s, P3(rest.m * (t[0] + rest.off), Z, G + K * Z - Y), wf); s[2] += 22 * wf * (1 - wf) }
                return Ring(c: s, U: S, a: line, b: line, k: 99, w: 0, z: pz) } } }

    /// 肉垫是鼓起来的小块：转到侧面时最窄也有正面的一半多；趾垫看不全就收掉，只留掌垫；都裁在爪子轮廓以内，不压墨线
    private func pads(_ p: Pose, _ f: Int, _ rest: Rest?, _ o: PawFrame) {
        let flop = o.front ? o.flop : rest?.fB ?? o.flop
        if flop > 0.4, !building, let r = rest, let F = r.F { let q = r.slot(f), k = F.k[q], dk = k[2] - k[1], an = atan2(dk[1] - 60, dk[0]) + PI / 2, look = dk[2] / len(dk) /* 脚底朝观众多少 */, X = P2(r.m * cos(an), sin(an)), Y = P2(-r.m * sin(an), cos(an)), w = r.S.paw[q] /* 爪子画在哪就跟到哪 */
            let mv = ease((1 - clamp(p.v.w)) * 8), b = mv != 0 ? span(o.n0) : SIMD4(repeating: 0) /* 正在站起来：爪子已经往脚的位置挪了，跟着画出来的那只走 */, x = lerp(r.m * (w[0] + (o.front ? r.off : r.offH)), b[0], mv), y = lerp(w[1] + r.oy, b[1], mv), d = r.D + 34 + k[2][2] + 26, z = pop(min((flop - 0.3) / 0.2, (look + 0.1) / 0.3)), Rx = lerp(w[2], b[2], mv) - 5, Ry = lerp(w[3], b[3], mv) - 5
            for s in PADS { part(plain: true); dot(x + X[0] * s[0] + Y[0] * s[1], y + X[1] * s[0] + Y[1] * s[1], d, X * (s[2] * z), Y * (s[3] * z)) { a, b in let l = max(1, (sq((a - x) / Rx) + sq((b - y) / Ry)).squareRoot()); return P2(x + (a - x) / l, y + (b - y) / l) } }; return }
        /* 肉垫长在爪底，跟着爪子转：爪心朝前时从侧面只看得到掌垫鼓出来的一点，朝着观众才是正面 */
        let r = o.front ? rest : nil, pad = clamp(p.v.pad) * o.a, k = building ? 1 : o.front ? (pad < 0.4 ? 0 : pad) * (r != nil ? pop((o.a - 0.3) / 0.3) : 1) : 0 // 收到四成以下就不画，不留小点
        if k == 0 { for _ in PADF { part(plain: true); _ = gone() }; return }
        func at(_ q: P3) -> P2 { P2(q[0], K * q[1] - q[2]) }; let c = o.pc + o.Fp * 7, X = at(-o.Fp), Y = at(o.S), d = c[1] + K * c[2] + o.lifted + 78, cc = at(c); var e = P3(0, 0, 0); for (v, r) in [(o.Fp, 48.5), (o.S, 51.5), (o.Upp, 37.5)] { let w = at(v) * (r * o.big); e += P3(w[0] * w[0], w[0] * w[1], w[1] * w[1]) }; let D = e[0] * e[2] - e[1] * e[1]
        /* 爪子还有几成在趴着的位置上，肉垫就跟着挪几成 */ var shift = P2(0, 0); if let r { let g = r.wf * (1 - o.a); if g != 0 { let q = r.S.paw[r.slot(f)]; shift = P2(g * (r.m * (q[0] + r.off) - cc[0]), g * (q[1] + r.oy - G - cc[1])) } }
        func fit(_ x: Double, _ y: Double, _ w: Double) -> P2 { let u = x - cc[0], v = y - G - cc[1], l = (u * u + v * v).squareRoot(), t = ((e[2] * u * u - 2 * e[1] * u * v + e[0] * v * v) / D).squareRoot(), m = t != 0 && !t.isNaN ? max(0, 1 - (4.5 + w) * t / l) : 1; return t > m ? P2(cc[0] + u * m / t, G + cc[1] + v * m / t) : P2(x, y) }
        for (i, s) in PADF.enumerated() { let z = k * o.big * pop(i > 0 ? (o.face - 0.2) / 0.22 : (o.face + 0.12) / 0.16), b = at(c + o.Fp * (-s[0] * o.big) + o.S * (s[1] * o.big) + o.Upp * (-38 * o.big * max(0, 1 - sq(s[0] / 52) - sq(s[1] / 55)).squareRoot())), (ax, ay) = plump(X * (s[2] * z), Y * (s[3] * z), 0.55 * min(s[2], s[3]) * z)
            let l0 = ((b - cc) * (b - cc)).sum().squareRoot(), n = (b - cc) / (l0 == 0 ? 1 : l0), q = fit(b[0], G + b[1], (sq((ax * n).sum()) + sq((ay * n).sum())).squareRoot()) /* 整块先挪进轮廓里 */, j = i > 0 ? pop(1.6 - (sq(q[0] - b[0]) + sq(q[1] - G - b[1])).squareRoot() / 9) : 1 // 趾垫转到爪子边上就收，不和旁边的挤在一起
            part(plain: true); dot(q[0] + shift[0], q[1] + shift[1], d, ax * j, ay * j) { x, y in fit(x - shift[0], y - shift[1], 0) + shift } } }

    /// 挠耳朵：小腿从大腿里伸到耳根，画在头前面。平时缩在胯里，看不见
    private func scratch(_ p: Pose, _ rest: Rest?) {
        let c = rest != nil ? p.rep.scr : nil, first = building; if !first && !((c?.a ?? 0) > 0) { part(); _ = gone(); _ = gone(); return }
        let a = clamp(c?.a ?? 0), m = rest?.m ?? 1, big = first ? 1 : a > 0 ? ease(a * 3) : 0, e = rest.map { P2($0.offH + 640, 560 + $0.oy) } ?? P2(0, G), X = a != 0 ? P2(lerp(rest!.offH + 505, c!.X, a), lerp(635 + rest!.oy, c!.Y, a)) : e, dep = rest.map { lerp($0.D - 200, 900, ease(a * 2.5)) } ?? -300
        func W(_ q: P2, _ d: Double) -> P3 { let Z = (d + K * (q[1] - G)) / (1 + K * K); return P3(m * q[0], Z, G + K * Z - q[1]) }
        let J = P2((e[0] + X[0]) / 2 - 10, (e[1] + X[1]) / 2 + 20 * a), q0 = e, q1 = a != 0 ? L2(L2(e, X, 0.5), J, 0.62) : e + P2(30, 20), q2 = a != 0 ? L2(X, J, 0.3) : e + P2(60, 40), q3 = a != 0 ? P2(X[0] + 4, X[1]) : e + P2(90, 60)
        part(); limb(14, cap: 6, seg: 28) { u in let x = L2(q0, q1, u), y = L2(q1, q2, u), z = L2(q2, q3, u), q = big != 0 ? L2(L2(x, y, u), L2(y, z, u), u) : e, r = (lerp(48, 37, ease(u * 1.05)) - 3) * big; return Ring(c: W(q, dep + 30 * u), U: P3(0, 1, K), a: r * 0.8, b: r, w: ease((u - 0.1) / 0.25) * ease(a * 4)) }
        let t = a != 0 ? c!.rot : 0, F = P3(-m * cos(t), 0, sin(t)), Up = P3(m * sin(t), 0, cos(t)); ball(W(X, dep + 30) + F * 7, F, P3(0, 1, 0), Up, 49 * big, 40 * big, 38 * big, -1e9, 0, 8) }
}
