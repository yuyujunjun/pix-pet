// 求姿势：某一刻全身的骨架。只读计划，不改它
import Foundation
public struct Leg { public var A: P3, J: [P3], W: P3, over: Double, foot: FootAt, F: P2, lay = 0.0, bone: P2? = nil } // lay、bone：腿越过前沿垂着时搭上几成、上下两节各多长
/// 贴着面拖的尾巴：每一节的俯角、水平转角，k 几成
public struct Lain { public var a: [Double], z: [Double], k: Double }
public struct PawAt { public var a: Double, chest: P2, head: P2 }
public struct Rep { public var reshape = false, paw: [PawAt?] = [nil, nil, nil], scr: (a: Double, X: Double, Y: Double, rot: Double)?, hx = 0.0, hy = 0.0, nose = 0.0, m = 1.0 }
public struct Att { var eye = 0.0, head = 0.0, earA = 0.0, earB = 0.0, sleepy = 0.0, nod = 0.0, blink = 0.0, away = 0.0 }
public final class Pose { public var t: Double, v: V, rep: Rep, deck: P2, tl: [Double], tb: Double, b: Double, chest: P3, pelv: P3, mid: P3, head: P3, legs: [Leg], ears: P2, call: Double, at: Att, face: Double, gaze: P2, q: Double, rf: Ref, sleepy: Double, yaw: Double, turn: Double, pitch: Double, hgaze: Double, blink: Double, lain: Lain?, off = 0.0 // off：脚下那条线离所在的面多高
    public subscript(_ f: Foot) -> Leg { get { legs[f.rawValue] } set { legs[f.rawValue] = newValue } }
    init(t: Double, v: V, rep: Rep, deck: P2, tl: [Double], tb: Double, b: Double, chest: P3, pelv: P3, mid: P3, head: P3, legs: [Leg], ears: P2, call: Double, at: Att, face: Double, gaze: P2, q: Double, rf: Ref, sleepy: Double, yaw: Double, turn: Double, pitch: Double, hgaze: Double, blink: Double) { self.t = t; self.v = v; self.rep = rep; self.deck = deck; self.tl = tl; self.tb = tb; self.b = b; self.chest = chest; self.pelv = pelv; self.mid = mid; self.head = head; self.legs = legs; self.ears = ears; self.call = call; self.at = at; self.face = face; self.gaze = gaze; self.q = q; self.rf = rf; self.sleepy = sleepy; self.yaw = yaw; self.turn = turn; self.pitch = pitch; self.hgaze = hgaze; self.blink = blink } }

private let PARTS: [[Double]] = [[1, 1, 0.3], [1, 0, 0.2], [0, 0, 0.85], [0, 0, 0], [0, 0, 0.3], [0, 0, 0.25]]
private func gauss(_ x: Double) -> Double { exp(-(x * x)) }
private func attend(_ pl: Plan, _ t: Double) -> Att {
    var o = Att(); func join(_ k: WritableKeyPath<Att, Double>, _ x: Double) { o[keyPath: k] = 1 - (1 - o[keyPath: k]) * (1 - x) }
    func one(_ q: Look) {
        if t < q.a || t > q.e + 1.6 { return }; let P = PARTS[q.kind.rawValue], R0 = P[2], f = q.snap
        func env(_ i: Double, _ di: Double, _ u: Double, _ du: Double) -> Double { ease((t - q.a - i * f) / (di * f)) * (1 - ease((t - q.e - u * f) / (du * f))) }
        func hill(_ c: Double, _ w: Double) -> Double { gauss((t - c) / w) }
        if P[0] > 0 { join(\.eye, env(0, 0.1, 0, 0.12)) }
        if P[1] > 0 { join(\.head, env(0.08, 0.34, 0.12, 0.5)); let s1 = sin(PI * clamp((t - q.a - 0.08) / 0.34)), s2 = sin(PI * clamp((t - q.e - 0.12) / 0.5)); o.nod += s1 * s1 + 0.6 * s2 * s2; if !q.nb { o.blink = max(o.blink, bump((t - q.a - 0.1) / 0.2)) }; o.away = max(o.away, bump((t - q.e) / 1.1)); if q.slow != 0 { o.blink = max(o.blink, pow(sin(PI * clamp((t - q.slow) / 0.6)), 1.2)) } }
        if R0 > 0 { let r = R0 * env(0, 0.12, 0, 0.3) * (q.kind == .ear ? 1 - 0.25 * hill(q.a + 0.55, 0.1) : 1); if q.kind == .stir || q.j != 0 { join(\.earB, r) }; if q.kind == .stir || q.j == 0 { join(\.earA, r) } }
        if q.kind == .snooze { join(\.earA, ease((t - q.a) / 0.08) * max(hill(q.a + 0.16, 0.09), 0.65 * hill(q.a + 0.48, 0.08))) }
        if q.kind == .stir { join(\.earA, ease((t - q.a) / 0.08) * hill(q.a + 0.14, 0.09)); join(\.earB, max(hill(q.a + 0.26, 0.09), 0.6 * hill(q.a + 0.55, 0.08))) }
        if q.kind == .drowsy { join(\.sleepy, ease((t - q.a - 0.12) / 0.5) * (1 - ease((t - q.e) / 0.7)) * (1 - 0.55 * bump((t - q.a - 0.85) / 0.5))) } }
    for c in pl.calls { for q in c.parts { one(q) } }; for q in pl.looks { one(q) }; return o }

/// 两段定长骨头，dir 是关节往哪边弯
private func ik(_ a: P3, _ b: P3, _ l1: Double, _ l2: Double, _ dir: P3) -> (j: P3, over: Double) {
    let d = b - a, D0 = len(d), D = D0 == 0 ? 1e-6 : D0, over = D / (l1 + l2), u = d / D, DD = min(D, (l1 + l2) * 0.9995), m = clamp((l1 * l1 - l2 * l2 + DD * DD) / (2 * DD * l1), -1, 1)
    var n = dir - u * (dir * u).sum(); let nl = len(n); if nl != 0 { n /= nl }
    return (a + u * l1 * m + n * l1 * (1 - m * m).squareRoot(), over) }
private let RATE = 330.0, DT = 1.0 / 60, LOOK = 10
/// 脚跨得比腿长时身体要沉多少：某一刻胸、胯各沉多少
private func dips(_ pl: Plan, _ t: Double) -> P2 {
    let w = pl.at(.w, t); var o = P2(0, 0); if w > 0.5 { return o }
    let x = pl.at(.x, t), z = pl.at(.z, t), H = RIG.half - pl.at(.cmp, t)
    for front in [true, false] {
        let y = pl.at(front ? .yawC : .yawP, t), F = fwd(y), S = left(y), q = (front ? [Foot.LF, .RF] : [.LH, .RH]).map { pl.foot($0, t) }; var sw = 0.0, up = 0.0
        for i in 0..<2 where !q[i].lock && q[i].h < 60 && !q[i].run { let s = bump(q[i].p); sw += i == 0 ? -s : s; up += s }
        let g = front ? 1.0 : -1.0, k = sw * (front ? 11 : 13), c = P2(x, z) + F * (g * H) + S * k + P2(pl.at(front ? .wCx : .wPx, t), pl.at(front ? .wCz : .wPz, t))
        var h = pl.at(front ? .dC : .dP, t) + pl.at(front ? .hC : .hP, t) + pl.airAt(t, front) + up * (front ? 6 : 7) + 24 * pl.at(.toe, t) + (front ? 1.5 * sin(2 * PI * t / 3) : 0)
        let a = front ? 12.0 : -4.0, m = front ? 46.0 : 26 + RIG.hock * 0.9, e = front ? 8.0 : 26.0, L = 0.95 * (front ? RIG.upper + RIG.fore : RIG.femur + RIG.tibia)
        for i in 0..<2 { let sd = i == 0 ? RIG.side : -RIG.side, D = c + F * (a + e) + S * sd - P2(q[i].x, q[i].z), d2 = (D * D).sum(), top = q[i].h + m + max(0, L * L - d2).squareRoot() + (front ? 34 : 18), dr = 55 * (1 - exp(-max(0, h - top) / 55)) * clamp(1 - 2 * w) * clamp((110 - q[i].h) / 50); h -= dr; o[front ? 0 : 1] += dr } }
    return o }
/// 给让腿的升降加速度上限：只看过去，所以打断时不会跳
private func calm(_ pl: Plan, _ t: Double, _ raw: P2) -> P2 {
    let a = t - 2 * Double(LOOK) * DT
    if !FEET.contains(where: { pl.steps[$0].contains { $0.b > a && $0.a < t } }) && [1, LOOK, 2 * LOOK].allSatisfy({ let d = dips(pl, t - Double($0) * DT); return abs(d[0] - raw[0]) < 0.05 && abs(d[1] - raw[1]) < 0.05 }) { return raw }
    var R = [raw]; for i in 1...(2 * LOOK) { R.append(dips(pl, t - Double(i) * DT)) }
    var o = P2(0, 0); for c in 0..<2 { var r = 0.0; for i in 0...LOOK { var lo = 1e9; for j in 0...LOOK { lo = min(lo, R[i + j][c] + RATE * DT * Double(j)) }; r = max(r, lo - RATE * DT * Double(i)) }; o[c] = r }; return o }
/// 爪子算不算在脸上：取最近四分之一秒的平均，头不会跟着跳
private func onFace(_ pl: Plan, _ p: Paw, _ t: Double) -> Double { var s = 0.0; for i in 0..<8 { s += clamp(pl.at(PAWCH[p.i][4], t - Double(i) * 0.035)) }; return s / 8 }
/// 腿够不着了：爪子朝肩胯那边带起来，腿最多伸到骨长的 1.04
private func tether(_ q: inout FootAt, _ A: P3, _ W: P3, _ o: Double) { let u = q.free, M = 1 + 0.18 * u, w = 0.04 + 0.04 * u; if o <= M { return }; let s = 1 - (M + w * (1 - exp((M - o) / w))) / o, D = (A - W) * s, k = lerp(clamp((D[2] - 4) / 8), 1, u); q.x += D[0] * k; q.z += D[1] * k; q.h += D[2]; q.pull = (D[0] * D[0] + D[1] * D[1]).squareRoot() * k; if D[2] > 4 { q.lock = false } }
/// 肘绕着肩爪连线往身体外侧撇：留 g 成在原来的方向
private func splay(_ N: P3, _ D: P3, _ out: P2, _ g: Double) -> P3 { func nz(_ x: Double) -> Double { x == 0 ? 1 : x }; let L = nz(len(N)), R = nz(len(D)), c = (out[0] * D[0] + out[1] * D[1]) / R / R, o = P3(out[0] - c * D[0], out[1] - c * D[1], -c * D[2]), w = max(0, 1 - g * g).squareRoot() / nz(len(o)), q = N / L * g + o * w; return q / nz(len(q)) * L }
private func elbow(_ A: inout P3, _ W: P3, _ F: P2, _ out: P2, _ q: inout FootAt, _ C: P3, _ P: P3) -> (j: P3, over: Double) {
    let a = q.free, l = RIG.upper + RIG.fore; var D = W - A, R = len(D)
    if R > l * 1.02 { let s = 1 - l * 1.02 / R; A += D * s; D *= 1 - s; R = l * 1.02 }
    if a == 0 { return ik(A, W, RIG.upper, RIG.fore, P3(-F[0], -F[1], 0.05)) }
    let k = ease(a * 2.5), near = clamp(0.5 + 0.5 * out[1]), n = -lerp(1, 0.4 * near, k), dir = P3(F[0] * n, F[1] * n + 0.6 * k * max(near, q.on), lerp(0.05, -1, k)); var r = ik(A, W, RIG.upper, RIG.fore, dir)
    let low = max(0, 108 - r.j[2]); if low > 0 { let up = 65 * k * (1 - q.on) * (1 - exp(-low / 50)); A[2] += up; D[2] -= up; R = len(D); r = ik(A, W, RIG.upper, RIG.fore, dir) }
    let m = (A[2] + W[2]) / 2, h = m - r.j[2], u = clamp((m - 58) / max(h, 1)), M = (A + W) / 2; if h > 0 && u < 1 { r.j = splay(r.j - M, D, out, lerp(1, u, k)) + M }
    let ax = P2((P[0] - C[0]) * F[0] + (P[1] - C[1]) * F[1], P[2] - C[2]), al0 = (ax * ax).sum().squareRoot(), al = al0 == 0 ? 1 : al0, tall = k * F[0] * F[0] * ease((-ax[1] / al - 0.3) / 0.35)
    if tall > 0 { let v = P2(-ax[1] / al, ax[0] / al); func side(_ z: P3) -> Double { ((z[0] - C[0]) * F[0] + (z[1] - C[1]) * F[1]) * v[0] + (z[2] - C[2]) * v[1] }
        let s0 = side(M), dn = side(r.j) - s0; if dn > 1 { r.j = M + splay(r.j - M, D, out, lerp(1, clamp((52 - s0) / dn, 0.1, 1), tall * ease(dn / 24))) } }
    q.fold = a * clamp((0.94 - R / l) / 0.3); return r }

extension Plan {
    /// 抬起来做事的爪子和头在画面上的位置
    private func rep(_ v: V, _ t: Double, _ ft: inout [FootAt], _ chest: P3, _ pelv: P3, _ head: P3, _ at: Att, _ b: Double, _ qh: Double, _ rf: Ref) -> Rep {
        let m = cos(v.yawC) > 0 ? -1.0 : 1.0, near = m > 0 ? 0 : 1, w = v.w > 0.999999 && ease(v.w) == 1 ? 1 : v.w, wf = w * w * (3 - 2 * w) * w, off = m * rf.x - REFX, RH = P2(310 - 17 * v.h, 462 - 169 * v.h - 6 * b)
        let hx = lerp(m * head[0], RH[0] + off, wf) - v.hdx, hy = lerp(G + K * head[1] - head[2], RH[1] + K * (rf.z - 26), wf) + wf * (6 * min(1.2, v.nod + at.nod) - 8 * at.head) - v.hdy
        let rot = ((-3 - 14 * v.tilt + 3 * v.h) * qh * m + v.roll) * RAD, cx = m * chest[0], px = m * pelv[0], cr = cos(rot), sr = sin(rot)
        var o = Rep(); o.reshape = v.tuck > 0.001 || v.tailF > 0.001 || v.sit > 0.001 || v.flop > 0.001 || v.flopB > 0.001
        for p in Paw.allCases { let c = PAWCH[p.i], a = clamp(v[c[0]]); if a < 0.001 { continue }; o.reshape = true; let hind = p == .k, i = hind ? near + 2 : p == .n ? near : 1 - near
            let q = ft[i], gy = G + K * q.z, x = v[c[1]], y = v[c[2]], k = v[c[4]], cc = hind ? px : cx, A = P2(cc - x, gy - y), B = P2(hx - x * cr + y * sr, hy - x * sr - y * cr), u = min(k, 2 - k), X = lerp(A[0], B[0], u), Y = lerp(A[1], B[1], u)
            o.paw[p.i] = PawAt(a: a, chest: P2(cc - X, gy - Y), head: P2((hx - X) * cr + (hy - Y) * sr, (hy - Y) * cr - (hx - X) * sr))
            if hind && k > 0.5 { o.scr = (a, X, Y, v.kr * RAD * a); continue }
            var n = FootAt(x: lerp(q.x, m * X, a), z: q.z, h: max(drop(m * X, t) - clamp(30 - y, 0, 10), lerp(q.h, gy - (hind ? 37 : 40) - Y, a))); n.free = a; n.rot = v[c[3]] * RAD * a; n.run = q.run; n.slide = q.slide; ft[i] = n }
        o.hx = m * hx; o.hy = hy; o.nose = v.nose * sin(t * 38); o.m = m; return o }

    public func pose(_ t: Double) -> Pose {
        var v = V(); for i in 0..<Ch.tracks { v.s[i] = tr.all[i].at(t) }
        if cos(v.yawC) < 0 { v.turnC *= -1; v.turnP *= -1 }
        v.flop = max(0, v.flop); v.flopB = max(0, at(.flop, t - 0.14)); v.flopH = max(0, at(.flop, t - 0.07))
        do { let q = clamp(v.h * 2.5) * (1 - clamp(v.flop)), lo = max(v.w, v.sit); v.va *= q; v.vs *= q; v.vb *= q; v.vh *= q; v.vl *= q; v.low *= v.w; v.rise *= v.w; v.hdx += v.va * 40 * lo; v.roll += v.va * 5 * lo; v.loaf = v.tuck * v.w * (1 - clamp(v.ring)) * (1 - clamp(v.flop)); v.hdy += v.vs * 28 * lo - v.low - 62 * v.loaf; v.x += v.va * 15 * v.sit * (cos(v.yawC) > 0 ? 1 : -1) }
        driveInto(&v, t); voiceInto(&v, t); v.gx = clamp(v.gx, -25, 25)
        do { let g = v.yawC - v.yawP, o = abs(g) - 1.36; if o > 0 { v.yawP += sign(g) * (o - 0.12 * (1 - exp(-o / 0.12))) } } // 脊柱只能扭这么多
        var ft: [FootAt] = [], swC = 0.0, swP = 0.0, upC = 0.0, upP = 0.0
        for f in FEET { let q = foot(f, t); ft.append(q); if !q.lock { let s = bump(q.p) * (q.h < 60 && !q.run ? 1 - clamp(v.lay) : 0), sd = f.left ? -s : s; if f.front { swC += sd; upC += s } else { swP += sd; upP += s } } }
        v.toe *= 1 - max(v.w, v.sit); if v.toe > 0 { for i in 0..<4 { ft[i].toe = v.toe; ft[i].h += 20 * v.toe } } // 踮起来：脚跟离地，身子跟着高
        var at = attend(self, t); let call = max(at.eye, at.head, at.earA, at.earB, at.sleepy); v.yawH += v.gz
        let wk = 1 - clamp(v.blink * 1.7 - 0.4); at.eye = 1 - (1 - at.eye) * (1 - v.aYou * wk); at.head = 1 - (1 - at.head) * (1 - 0.9 * v.aYou * wk); at.earA = 1 - (1 - at.earA) * (1 - max(v.mEar, v.aE)); at.earB = 1 - (1 - at.earB) * (1 - max(v.mEar, -v.aE))
        v.ex += v.aX * wk; v.ey += v.aY * wk; v.hy = clamp(v.hy + v.aH * wk * (1 - clamp(abs(v.hy) * 1.4)), -0.85, 0.85); v.headU += v.mHead * (1 - v.w); if v.blink < 0.95 { v.blink = max(v.blink, v.mLid) }
        v.hy = clamp(v.hy + sign(v.gx) * 0.42 * max(0, abs(v.gx) - 11) / 13 * (1 - clamp(abs(v.hy) * 1.4)), -0.85, 0.85); let tl0 = v.mTail * (1 - v.w); v.tail = max(0, v.tail + tl0)
        let qh = -cos(v.yawH)
        do { var paws = 0.0; for p in Paw.allCases { let a = v[PAWCH[p.i][0]]; if a != 0 { paws = max(paws, a * onFace(self, p, t)) } }
            let own = (1 - at.head) * clamp(v.h * 2.5) * (1 - clamp(v.flop * 3)) * (1 - paws) * (1 - v.att); v.hy -= qh * 0.38 * own * (1 - clamp(abs(v.hy) / 0.5)); v.ex -= qh * 4.5 * own * (1 - clamp(abs(v.ex) / 6)) }
        let face = clamp(v.look + v.gx - 11 * qh * (1 - v.w), -26, 26), S = face * (1 - at.head)
        let gaze = P2(clamp(clamp(v.ex + face * 0.22 - 1.5 * qh, -11, 11) - at.away * 7 * qh, -11, 11) * (1 - at.eye) - S * 0.28 * at.eye - 14 * tanh(v.toss), clamp(v.ey - 1, -11, 11) * (1 - at.eye))
        v.nod = min(1.2, v.nod + at.nod)
        let b = sin(2 * PI * t / 3), wig = v.wig * sin(t * 26) * 9, SC = left(v.yawC), SP = left(v.yawP), FC = fwd(v.yawC), FP = fwd(v.yawP), H = RIG.half - v.cmp
        var chest = P3(v.x + FC[0] * H + SC[0] * swC * 11 + v.wCx, v.z + FC[1] * H + SC[1] * swC * 11 + v.wCz, v.dC + v.hC + 44 * v.toe + airAt(t, true) + upC * 6 + b * 1.5)
        var pelv = P3(v.x - FP[0] * H + SP[0] * (swP * 13 + wig) + v.wPx, v.z - FP[1] * H + SP[1] * (swP * 13 + wig) + v.wPz, v.dP + v.hP + 44 * v.toe + airAt(t, false) + upP * 7)
        if v.rump != 0 { pelv[0] += v.rump * sin(t * 19) * 15; pelv[2] += v.rump * cos(t * 19) * 9 }
        let cb = P3(v.x + FC[0] * H + v.wCx * 0.8, v.z + FC[1] * H + v.wCz * 0.8, v.hC + 44 * v.toe + v.dC * 0.55 + airAt(t, true)), hy = v.hy * (1 - at.head) + v.toss
        var head = P3(cb[0] + FC[0] * v.headF + 44 * sin(hy), cb[1] + FC[1] * v.headF - 44 * (1 - cos(hy)), cb[2] + v.headU + upC * 2 + (b * 2 + at.head * 8) * (1 - v.lay) - v.nod * 17 + v.snf * sin(t * 19) * 4)
        if v.w <= 0.5 { var raw = P2(0, 0) // 步子跨大时重心自动下沉，腿不会被拉过骨长
            for f in FEET { let F = f.front, q = ft[f.rawValue], c = F ? chest : pelv, D = F ? FC : FP, s = F ? SC : SP, sd = f.left ? RIG.side : -RIG.side, o = F ? 20.0 : 22.0, m = F ? 46.0 : 26 + RIG.hock * 0.9
                let d = P2(c[0], c[1]) + D * o + s * sd - P2(q.x, q.z), L = 0.95 * (F ? RIG.upper + RIG.fore : RIG.femur + RIG.tibia), top = q.h + m + max(0, L * L - (d * d).sum()).squareRoot() + (F ? 34 : 18), dr = 55 * (1 - exp(-max(0, c[2] - top) / 55)) * clamp(1 - 2 * v.w) * clamp((110 - q.h) / 50)
                if F { chest[2] -= dr; head[2] -= dr * 0.7; raw[0] += dr } else { pelv[2] -= dr; raw[1] += dr } }
            let k = calm(self, t, raw); chest[2] += raw[0] - k[0]; head[2] += (raw[0] - k[0]) * 0.7; pelv[2] += raw[1] - k[1] }
        let firm = (1 - clamp(v.w * 2)) * (1 - clamp(v.sit * 2))
        do { // 躯干是一根有长度的骨头：不像皮筋一样拉开，也不许压扁
            let D = pelv - chest, L = len(D), M = 308.0, flat = (D[0] * D[0] + D[1] * D[1]).squareRoot()
            if L > M && firm > 0 && flat > 1 { let want = M + 7 * (1 - exp((M - L) / 7)), wide = max(flat * 0.7, max(0, want * want - D[2] * D[2]).squareRoot()), tall = min(abs(D[2]), max(0, want * want - wide * wide).squareRoot())
                let q = P3(wide / flat, wide / flat, abs(D[2]) > 1 ? tall / abs(D[2]) : 1); for i in 0..<3 { let u = max(0, 1 - q[i]) * firm * 0.5 * D[i]; pelv[i] -= u; chest[i] += u; head[i] += u } }
            else if L < 224 && firm > 0 { let u = ((200 + 24 * exp((L - 224) / 24)) / max(L, 1) - 1) * firm * 0.5; pelv += D * u; chest -= D * u; head -= D * u } }
        do { // 脖子也有长度
            let D = head - chest, N = len(D), want = N < 104 ? 88 + 16 * exp((N - 104) / 16) : N > 198 ? 198 + 9 * (1 - exp((198 - N) / 9)) : N
            if firm > 0 && want != N { if want < N { head += D * ((want / N - 1) * firm) } else { let u = P3(FC[0] * 0.8, FC[1] * 0.8, 0.6), B = (D * u).sum(), s = -B + max(0, B * B + want * want - N * N).squareRoot(); head += u * (s * firm) } } }
        var mid = (chest + pelv) / 2; do { let D = chest - pelv, l0 = len(D), l = l0 == 0 ? 1 : l0, u = D[2] / l, n = P3(-u * D[0] / l, -u * D[1] / l, 1 - u * u); mid += n * ((v.arch + 4) / max(0.35, len(n))) }
        let rf = refAt(t, v), lying = clamp(v.w), rp = rep(v, t, &ft, chest, pelv, head, at, b, qh * (1 - at.head), rf), toLeft = cos(v.yawC) <= 0; var legs: [Leg] = []
        for f in FEET {
            let front = f.front, sd = f.left ? 1.0 : -1.0, F = front ? FC : FP, S = front ? SC : SP, c = front ? chest : pelv, o = front ? 12.0 : -4.0; var q = ft[f.rawValue]
            var A = P3(c[0] + F[0] * o + S[0] * sd * RIG.side, c[1] + F[1] * o + S[1] * sd * RIG.side, c[2] - (front ? 34 : 18)); let nf: Paw = f.left == toLeft ? .n : .f
            if front && lying > 0 && q.free > 0 { let m = rf.m, near = (m > 0) == f.left, k = lying * lying * (3 - 2 * lying) * clamp(q.free * 2) * onFace(self, nf, t), X = m * ((near ? 430 : 338) - REFX) + rf.x, H = G + K * A[1] - (near ? 512 : 520) - K * (rf.z - 26); A[0] += (X - A[0]) * k; A[2] += (H - A[2]) * k }
            if front && q.free > 0 { // 肩长在胸上：身子立起来，伸直去够的手臂从胸前伸出去，不从肋侧；还不够，肩再往前送，送到手臂刚好伸直
                let D = chest - pelv, s = clamp(D[2] / max(len(D), 1)), u = (1 - s * s).squareRoot(), far = len(P3(q.x, q.z, q.h + 46) - A) / (RIG.upper + RIG.fore), k = q.free * (1 - lying) * ease((far - 0.95) / 0.15)
                func slide(_ d: Double) { A[0] += F[0] * d; A[1] += F[1] * d }; slide((o * u + 34 * s - o) * k); A[2] += (o * s - 34 * u + 34) * k
                slide(clamp(len(P3(q.x, q.z, q.h + 46) - A) - RIG.upper - RIG.fore, 0, 60) * s * k) }
            if front { func wrist() -> P3 { P3(q.x - F[0] * 8, q.z - F[1] * 8, q.h + 46) }
                let w0 = wrist(); tether(&q, A, w0, len(w0 - A) / (RIG.upper + RIG.fore)); var W = wrist(); let near = clamp(0.5 + 0.5 * sd * S[1]); var on = 0.0
                if q.free > 0, let c = rp.paw[nf.i]?.head { on = q.free * ease((1.5 - (c[0] / 184 * (c[0] / 184) + c[1] / 128 * (c[1] / 128)).squareRoot()) / 0.5) }
                let deep = 110 * on * max(near, clamp(v.w)); W[1] += deep; W[2] += deep * K; q.on = on
                let go = on == 0 ? 0 : clamp((W[0] - A[0]) * F[0] + (W[1] - A[1]) * F[1] - 50, 0, 75) * on * (1 - near) * onFace(self, nf, t); A[0] += F[0] * go; A[1] += F[1] * go
                let r = elbow(&A, W, F, S * sd, &q, chest, pelv); legs.append(Leg(A: A, J: [r.j], W: W, over: r.over, foot: q, F: F)) }
            else { let back = clamp((c[0] - q.x) * F[0] + (c[1] - q.z) * F[1], -120, 120), up = cos(0.42 - back * 0.0022) * clamp(c[2] / 230, 0.3, 1), lie = (1 - up * up).squareRoot()
                func hockAt() -> P3 { P3(q.x - F[0] * RIG.hock * lie, q.z - F[1] * RIG.hock * lie, q.h + 26 + RIG.hock * up) }
                let h0 = hockAt(); tether(&q, A, h0, len(h0 - A) / (RIG.femur + RIG.tibia)); let hk = hockAt(), r = ik(A, hk, RIG.femur, RIG.tibia, P3(F[0], F[1], 0.1)); legs.append(Leg(A: A, J: [r.j, hk], W: P3(q.x - F[0] * 8, q.z - F[1] * 8, q.h + 40), over: r.over, foot: q, F: F)) } }
        var ears = P2(0, 0); for j in 0..<2 { let st = v.still, s = j == 1 ? 1.0 : -1.0
            func nap(_ T: Double) -> Double { let u = t.truncatingRemainder(dividingBy: T); return gauss((u - 0.55 - 0.11 * s) / 0.115) * max(v.w, v.lay) * v.blink + 0.48 * gauss((u - 3.8 - 0.1 * s) / 0.12) * ease((v.w - 0.9) / 0.1) * v.blink }
            var e = 0.0; for q in earTw where q.j == j || q.j == 2 { e += q.k * gauss((t - q.t) / 0.11) * ease((t - q.from) / 0.08) }
            ears[j] = min(1.15, lerp(nap(6), nap(53), st) + (1 - st) * (e + (j == 1 ? at.earB : at.earA))) + (j == 1 ? v.flatB : v.flatA) }
        let lag = lerp(0.03, 0.3, clamp(0.5 + 2.5 * (v.tail - self.at(.tail, t - 0.3)))) * (1 - 0.75 * clamp(v.tailIn))
        func lidOf(_ b: Double) -> Double { clamp(b * (1 - at.eye * (1 - ease((b - 0.45) / 0.4)))) }
        var lid = lidOf(v.blink); if at.eye > 0.01 { for i in 1..<6 { let b = self.at(.blink, t - Double(i) / 60); if b > 0.5 { lid = max(lid, (lidOf(min(1, b)) - 0.19 * Double(i)) * at.eye) } } }
        let deck = placeAt(t).deck, fq = qh * (1 - at.head)
        let o = Pose(t: t, v: v, rep: rp, deck: P2(deck.x0, deck.x1), tl: (0..<26).map { max(0, self.at(.tail, t - lag * Double($0) / 25) + tl0) }, tb: clamp(v.tail), b: b, chest: chest, pelv: pelv, mid: mid, head: head, legs: legs, ears: ears, call: call, at: at, face: S, gaze: gaze, q: fq, rf: rf, sleepy: at.sleepy, yaw: PI / 2 - (hy - 0.09 * fq), turn: hy, pitch: 0.2 * v.nod, hgaze: v.pit * (1 - at.head) + v.chin, blink: max(at.blink, lid)); o.off = v.fl - deck.y
        sipInto(o); if v.lay > 0.001 || OVER.contains(where: { v[$0] > 0.001 }) { layDown(o, t) }; return o }
    /// 尾巴各段看到的是稍早一点的胯，所以会拖后再跟上
    func trail(_ p: Pose, _ d: Double) -> Double { let u = d / 0.18, w = tr.yawC.rate(p.t - 0.1, 0.16); return at(.yawP, p.t - 0.2 * u) + p.v.yawP - at(.yawP, p.t) - 0.1 * u * w * clamp(1 - 2 * p.v.w) }
}
