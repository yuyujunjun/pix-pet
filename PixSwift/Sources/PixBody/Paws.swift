// 爪子和球：照此刻真实的爪子位置，说球被推了、按住了还是抱着。球在哪由外面给
import Foundation
/// 手头这个动作和球的约定（动画排好的），加上强弱 k、按着没有 hit（只判一次）
public final class Hold { let w: WantBall; var k = 1.0, hit: Bool?; init(_ w: WantBall) { self.w = w }
    /// 抱着的起止时刻、张开爪子的时刻、松手时横着多快
    public var carry: (Double, Double)? { w.carry.map { ($0[0], $0[1]) } }; public var open: Double? { w.open }; public var launch: Double { w.launch?[0] ?? 0 } }
/// 调用方留着的，记这一趟抓着没有、从哪抓起、上一步爪子在哪
public final class Grip { public var ok: Bool?; var from: P2?, open: P2?, last: [P2?] = [nil, nil]; public init() {} }
/// 爪子对球做了什么：push 推（nx 方向、pen 压入多深、v 该有的速度），rest 挨着，hold 按住，carry 抱着或叼着走（free 已经张开爪子）
public struct Pawed { public enum Kind { case push, rest, hold, carry }
    public var kind: Kind, x = 0.0, y = 0.0, free = false, end = false, nx = 0.0, pen = 0.0, v = 0.0 }
private let R = BALL.R
/// 仰着时两只前爪中间在画面哪里。和 anim/shapes.js 翻身的骨架是同一套数，这里只要前爪的末端：root 腿根，其余是爪子在每种样子里的位置，都是 [沿身长, 往观众那侧, 往肚皮那侧]
private struct Fore { let root: P3, lie: P3, tuck: P3, up: P3, side: P3, limp: P3 }
private let FORE = [Fore(root: P3(430, 66, 12), lie: P3(300, 96, 108), tuck: P3(408, 32, 162), up: P3(452, 44, 214), side: P3(392, -34, 150), limp: P3(424, 58, 176)),
                    Fore(root: P3(396, -66, 12), lie: P3(190, -60, 140), tuck: P3(380, -36, 160), up: P3(424, -44, 208), side: P3(346, -78, 140), limp: P3(392, -60, 166))]
private func hugging(_ v: V, _ t: Double) -> P2 {
    func mix(_ a: P3, _ b: P3, _ k: Double) -> P3 { a + (b - a) * k }
    let u = clamp(v.flop, 0, 1.1), h = v.hug * ease((u - 0.6) / 0.35); var sum = P2(0, 0)
    for L in FORE {
        let sd = sign(L.root[1]), sway = sin(t * 2.1 + sd) * 5 * u, shiver = sin(t * 25 + sd * 1.2) * 20 * v.jig * u
        var p = mix(mix(L.lie, L.tuck, ease(u / 0.38)), L.up, ease((u - 0.62) / 0.38)); p = mix(p, mix(L.side, L.limp, ease((u - 0.5) * 2)), clamp(v.limp) * ease(u * 2.6))
        p = P3(p[0] - 30 * h + sway + shiver, p[1] * (1 - 0.25 * h), p[2] - 44 * h)
        let D = p - L.root, l = or(len(D), 1), q = L.root + D / l * min(l, 194 * 0.985), e = ease((q[0] - 380) / 300) // 够不着就伸直，骨头不拉长
        let along = lerp(v.flop, v.flopB, e), a = 2.62 * along, c = cos(a), s = sin(a), Z = q[1] * c + q[2] * s, H = q[1] * s - q[2] * c
        sum += P2(q[0] + lerp(64, 26, e) * ease(along * 1.7), 512 + K * Z - H) }
    return sum / 2 }
extension Life {
    /// 每推进一步问一次：球此刻在 x、离地 y（里面按脚下那个面算）
    public func paws(_ t: Double, _ x: Double, _ y: Double, _ m: Grip, _ dt: Double = 1.0 / 120) -> Pawed? { let fl = plan.at(.fl, t); var r = pawing(t, P2(x, y - fl), m, dt); if r?.kind == .carry { r!.y += fl }; return r }
    private func pawing(_ t: Double, _ q: P2, _ m: Grip, _ dt: Double) -> Pawed? {
        guard let task else { return nil }; let p = plan, w = task.w, pin = w.pin, car = w.carry, grab = pin?[0] ?? car?[0] ?? 0
        if grab != 0 && t >= grab && m.ok == nil { m.ok = pinned(t, q) } // 落爪那一刻球已经不在了，就是扑空
        let got = m.ok == true
        if let pin, got, t >= pin[0], t < pin[1] { m.last = [nil, nil]; return Pawed(kind: .hold) }
        if let car, got, t >= car[0], t < car[1] {
            let s = p.pose(t + dt), from = m.from ?? q; m.from = from; var r = Pawed(kind: .carry, end: t + dt >= car[1])
            if w.part == "mouth" { let M = mouthAt(s), o = thing(toy), u = ease((t - car[0]) / 0.15); r.x = lerp(from[0], M[0] + p.dir2(t) * 12, u); r.y = max(0, lerp(from[1], lineOf(o?.z ?? 60) - M[1] - 16 - (o?.r ?? 40), u)); return r }
            let d: Double = p.dir < 0 ? 1 : -1, k = hugging(s.v, t + dt), hx = d * (d * s.rf.x - 480 + k[0] + 78), hy = G + K * BALL.BZ - R - (k[1] - 34)
            let u = ease((t - car[0]) / 0.75), open = w.open ?? 1e9; r.x = lerp(from[0], hx, u); r.y = max(0, lerp(from[1], hy, u)); r.free = t >= open
            if t < open { m.open = P2(r.x, r.y) } else if let o = m.open { let z = t + dt - open; r.x = o[0] + d * 170 * z; r.y = max(0, o[1] + 120 * z - 1200 * z * z) }
            return r }
        if q[1] >= 40 || t >= p.t + 0.1 { return nil }
        if let pin, t > pin[0] - 0.5, t < pin[1] { return nil }; if let car, t < car[1] + 0.5 { return nil }
        let s = p.pose(t + dt), d: Double = p.dir < 0 ? 1 : -1; var r: Pawed?
        for f in [Foot.LF, .RF] {
            let z = s[f].foot, c = P2(z.x, z.h + 40), l = m.last[f.rawValue]; m.last[f.rawValue] = c; guard let l, !z.lock else { continue } // 只有在动的爪子会推球
            let dx = q[0] - c[0], dy = R - c[1], D = or(Foundation.hypot(dx, dy), 1), nx = dx / D, ny = dy / D, tl = z.free != 0 ? z.rot : 0, lx = d * nx * cos(tl) - ny * sin(tl), ly = -d * nx * sin(tl) - ny * cos(tl), rp = 1 / Foundation.hypot(lx / lerp(64, 52, z.free), ly / 41) + 3, pen = R + 3 + rp - D
            if pen <= 0 { continue }
            var h = [0.0, 1.0]; for g in w.hits where w.a + g[0] <= t { h = g }
            let vn = (c[0] - l[0]) / dt * nx + (c[1] - l[1]) / dt * ny, hit = max(0, vn) * h[1], v = min(860, hit > 60 && h.count > 2 && h[2] != 0 ? h[2] * task.k : hit) // 第三个数是这一下该让球跑多快，按动作强弱放大缩小，不受采样时刻影响
            if abs(nx) < 0.12 { r = r ?? Pawed(kind: .rest); continue }
            r = Pawed(kind: .push, nx: nx, pen: pen, v: v * sign(nx)) }
        return r }
    /// 落爪那一刻按没按着，只判一次
    @discardableResult func pinned(_ t: Double, _ q: P2?) -> Bool {
        guard let task else { return false }
        if task.hit == nil { task.hit = task.w.part == "mouth" ? plan.bites.indices.contains { meets($0) } : q != nil && gap(t + 0.06, q!) < 45; if task.hit == false { misses.append(t) } }
        return task.hit! }
    /// 两只前爪离球面还有多远（负数为压入）
    private func gap(_ t: Double, _ q: P2) -> Double { let s = plan.pose(t); func far(_ f: Foot) -> Double { let z = s[f].foot, dx = q[0] - z.x, dy = R + q[1] - z.h - 40, D = or(Foundation.hypot(dx, dy), 1); return D - R - 1 / Foundation.hypot(dx / D / 52, dy / D / 41) }; return min(far(.LF), far(.RF)) }
}
