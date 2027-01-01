// 疯跑里的招：打滑掉头、蹬墙、冲一段不停。段与段之间交接的是 hot，下一段从这里接着算，速度不清零。先后做哪些、墙在哪，由身体排
import Foundation
private let DT = 1.0 / 60, YAW = 0.2, H = RIG.half, RUN = "zoom"
/// 按 [秒, 速度] 的表把路程加起来：两点之间速度直着变
private func glide(_ L: [P2]) -> (Double) -> Double { { t in var s = 0.0; for i in 1..<L.count { let a = L[i - 1], b = L[i], q = clamp((t - a[0]) / (b[0] - a[0])); s += (b[0] - a[0]) * (a[1] * q + (b[1] - a[1]) * q * q / 2) }; let l = L[L.count - 1]; return s + max(0, t - l[0]) * l[1] } }
/// 蹬墙：身子中点离墙多远；整个腾空多久；离地后多久前爪撑上墙、后脚踩上墙、蹬开；弹出去多快
enum WALL { static let reach = 236.0, T = 0.7, touch = 0.2, hind = 0.38, leave = 0.52, out = 760.0 }
private func pair(_ d: Double, _ front: Bool) -> [Foot] { front ? (d < 0 ? [.LF, .RF] : [.RF, .LF]) : (d < 0 ? [.LH, .RH] : [.RH, .LH]) } // 近侧、远侧

extension Plan {
    /// 正跑着猛一回头：前爪抓地滑一小段，屁股绕着前身甩过来。从 hot 接起，前爪刚好要落
    @discardableResult func skid() -> Plan {
        let b = t, d = dir, n = -d, k = tr, V = hot!.V, lift = hot!.lift ?? [:], D = 0.54, N = Int(ceil(D / DT)), S = POSE.stand, y0 = k.yawC.at(b), z0 = at(.z, b), to = d < 0 ? YAW : PI - YAW, amp = clamp(V / GAITS[RUN]!.v, 0.3, 1), cx = at(.x, b) + cos(y0) * H, cz = z0 + sin(y0) * H
        let slide = glide([P2(0, V), P2(0.1, V * 0.42), P2(0.27, 0), P2(0.4, 0), P2(D, n * d * 330)])
        func yC(_ t: Double) -> Double { lerp(y0, to, ease((t - 0.02) / 0.44)) }; func yP(_ t: Double) -> Double { lerp(y0, to, ease((t - 0.06) / 0.47)) }; func Y(_ f: (Double) -> Double) -> [Double] { (0...N).map { f(Double($0) * DT) } }
        func hump(_ t: Double, _ a: Double, _ z: Double) -> Double { ease(t / a) * (1 - ease((t - z) / (D + 0.1 - z))) }
        seize(b, true); lane(.x, b, Y { cx + d * slide($0) - cos(yC($0)) * H }, 14); lane(.z, b, Y { cz - sin(yC($0)) * H }, 14); lane(.yawC, b, Y(yC), 12); lane(.yawP, b, Y(yP), 12)
        for (c, v) in [(Ch.hC, -34.0), (.hP, -84), (.headU, -20), (.headF, -6), (.arch, 24), (.cmp, 12), (.tail, -0.35)] { let s = S[c]; lane(c, b, Y { s + v * amp * hump($0, 0.16, 0.3) }, 14) }; k.roll.to(b, b + 0.2, -11 * amp).to(b + 0.32, b + D, 0)
        headTurn(b + 0.04, n); k.hy.to(b, b + 0.16, n * 0.8).to(b + 0.36, b + D, 0)
        dir = n // 前爪贴地滑，滑停了再各挪半步；后脚悬着甩过去，落一下，再站到新的位置
        for (j, f) in pair(d, true).enumerated() { let i = Double(j), q = lastStep(f), w = 90 * amp - 14 * i; steps[f].append(Step(a: q.b, b: b + 0.29, p: q.q, q: P2(inside(q.q[0] + d * w), q.q[1]), slide: true)); step(f, b + 0.3 + 0.07 * i, b + 0.45 + 0.07 * i, home(f, b + D), 26) }
        for (j, f) in pair(d, false).enumerated() { let i = Double(j); step(f, max(lift[f] ?? b, lastStep(f).b), b + 0.23 + 0.05 * i, home(f, b + 0.27 + 0.05 * i), 0); lastStep(f).swing = Swing(h0: 0, H: 46); step(f, b + 0.33 + 0.06 * i, b + 0.47 + 0.05 * i, home(f, b + D), 30) } // 跟着身子甩，不走直线
        lock(b, b + D - 0.08, "skid"); st("打滑掉头", b, b + D); t = b + Double(N) * DT; hot = Hot(V: 330, phi: 0); return self }
    /// 冲到墙跟前跳起来，前脚后脚先后踩上墙，拧身，反方向弹出去。W 墙的世界 x。从 hot 接起，后脚刚踩实
    @discardableResult func wallKick(_ W: Double) -> Plan {
        let b = t, d = dir, n = -d, k = tr, V = hot!.V, lift = hot!.lift ?? [:], off = b + 0.17, on = off + WALL.T, x0 = at(.x, b), z = at(.z, b), h = GRAV * WALL.T * WALL.T / 8, v = GRAV * WALL.T / 2, tc = 0.17 + WALL.touch, th = 0.17 + WALL.hind, tl = 0.17 + WALL.leave
        let away = d * (W - x0) - WALL.reach, E = on + 0.1 - b, N = Int(ceil(E / DT)), y0 = at(.yawC, b), to = d < 0 ? YAW : PI - YAW, Vin = max(200, (away - V * 0.085) / (tc - 0.055))
        let run = glide([P2(0, V), P2(0.17, Vin), P2(tc - 0.02, Vin), P2(tc + 0.08, 0), P2(tl - 0.08, 0), P2(tl + 0.03, -WALL.out), P2(E, -WALL.out)]); func Y(_ f: (Double) -> Double) -> [Double] { (0...N).map { f(Double($0) * DT) } }; seize(b, true)
        lane(.x, b, Y { x0 + d * run($0) }, 16); lane(.yawC, b, Y { lerp(y0, to, ease(($0 - tc - 0.02) / 0.27)) }, 16); lane(.yawP, b, Y { lerp(y0, to, ease(($0 - tc - 0.04) / 0.27)) }, 16)
        let c0 = k.hC.end, p0 = k.hP.end; launch(off, Arc(dy: 0, up: v / GRAV, T: WALL.T, h: h, v0: v, v1: 0), deck.y, [c0, c0 + 150], [p0, p0 + 110]) // 上身立起来撑墙，拧过去以后放平，后腿蹬直
        k.hC.to(off, off + 0.19, 348).to(off + 0.22, off + 0.4, 236).to(off + 0.5, on - 0.06, 214); k.hP.to(off + 0.08, off + 0.2, 176).to(off + 0.22, off + 0.4, 228).to(off + 0.46, on + 0.06, 258)
        touch(on - 0.05, on + 0.07, v, [214, 80], [258, 80]); k.arch.to(b, off + 0.18, 6).to(off + 0.24, off + 0.4, 58).to(off + 0.42, off + 0.56, -14).to(on - 0.06, on + 0.1, 0); k.cmp.to(b, off + 0.18, 54).to(off + 0.22, off + 0.4, 14).to(off + 0.42, off + 0.54, 0); k.roll.to(off + 0.1, off + 0.3, -12).to(off + 0.36, on, 0)
        k.tail.to(b, off + 0.2, 1.5).to(off + 0.4, on, 0.7); k.headU.to(b, off + 0.16, 104); k.headF.to(b, off + 0.16, 40).to(off + 0.26, off + 0.46, 78); for e in [Ch.flatA, .flatB] { k[e].to(off, off + 0.2, 0.7) }
        headTurn(b + tc - 0.04, n); k.hy.to(b + tc - 0.04, b + tc + 0.12, n * 0.8).to(b + tl, on, 0); dir = n
        func spot(_ f: Foot, _ y: Double, _ i: Double, _ a: Double, _ c: Double, _ e: Double) -> Step { let q = lastStep(f), s = Step(a: max(a, q.b), b: c, p: q.q, q: P2(W - d * 10, z + (i > 0 ? 34 : -34)), y0: footing(q), y1: deck.y + y - 24 * i, brisk: true), l = Step(a: e, b: 0, p: s.q, q: s.q, y0: s.y1, y1: deck.y, brisk: true, air: true); steps[f] += [s, l]; return l }
        for (j, f) in pair(d, true).enumerated() { let i = Double(j), s = spot(f, 452, i, lift[f] ?? b + 0.04, b + tc - 0.02 + 0.03 * i, b + tc + 0.03 + 0.07 * i); s.b = on - 0.05 + 0.03 * i; s.q = home(f, on + 0.1) } // 近侧的先松开，身子才拧得过去
        for (j, f) in pair(d, false).enumerated() { let i = Double(j), s = spot(f, 262, i, off + 0.03, b + th - 0.03 + 0.03 * i, b + tl + 0.02 * i); s.b = on + 0.06 + 0.03 * i; s.q = home(f, on + 0.1) }
        lock(b, on + 0.1, "airborne"); st("蹬墙", b, on + 0.1); t = b + Double(N) * DT; hot = Hot(V: WALL.out, phi: 0.78); return self }
    /// 沿现在的朝向跑到 X。cut 见 dash；不给就是跑完刹住。还没跑起来又太近时返回 false
    @discardableResult func sprint(_ X: Double, _ cut: Double? = nil) -> Bool { let D = dir * (X - tr.x.end), h = hot; if D < (h != nil ? 150 : GAITS[RUN]!.min) { return false }; hot = nil; var o = Ask(); o.cut = cut; o.from = h; dash(RUN, D, o); return true }
    /// 跑到一半接过来的，步子不在点上，又没有余地再跑两步：先停稳，不硬跳
    func offBeat() -> Bool { hot != nil && hot!.phi == nil && hot!.lift == nil }
    func gather() { if offBeat() { hot = nil; halt(t) } }
    /// 掉头：正跑着就打滑甩过来，站着的压低一拧身。跑着但刚落地、步子不在点上时先顺势再冲两步
    @discardableResult func whip(_ room: Double = 1e9) -> Plan {
        if hot != nil && hot!.lift == nil && room < 200 { hot = nil; halt(t) } // 前面没地方了：刹住再拧身
        if hot == nil { return wheel(0.6, 0.45) }; if hot!.lift == nil { sprint(tr.x.end + dir * min(room, 380), 0.5) }; return hot?.lift != nil ? skid() : wheel(0.6, 0.45) }
    /// 跑着的收住
    @discardableResult func windDown() -> Plan { let h = hot!; hot = nil; let r = dir > 0 ? room[1] - tr.x.end : tr.x.end - room[0]; var o = Ask(); o.from = h; return dash(RUN, clamp(h.V * 0.55, 60, max(60, r)), o) }
}
