// 由 tools/port.js 从 anim/prop.js 转来，再手工校过
import Foundation
// 撑着换姿势：身子在空间里压低、侧倾、转动，撑着的点钉住不动，腿和头由骨头连着跟过去，画面是投影出来的。
// 趴在台边的几个姿势（POSE 里 bed 的那些）都走这里。一个姿势只写停稳时的样子：胸和胯多低、往哪边侧、脖子朝哪、哪几条腿越过前沿垂着；怎么下去、怎么起来由下面同一套先后排出来：
// 下去：四脚站定 → 两肘先后着台、胸贴台 → 胯往一侧落 → 重心移开 → 要垂的腿抬过沿、松掉 → 头最后放下
// 起来：头先抬 → 垂着的腿收回来踩实 → 前身撑起 → 后身顶起
// 坐标：台面高 0，前沿在 z = 台面 z + deep。over 的四条通道 onF ofF onH ofH（近前 远前 近后 远后）：0 踩在台上，0.5 搭在沿上，1 垂直垂着，过 1 是晃过头。
// onB ofB（近后 远后）是贴着面往后撇开的后腿：0 收在胯下，1 伸直了；身子侧倒时两条都在肚皮那边
private let NT = 26, PAD = 32.0 // PAD：腿有多粗，搭在面上时骨头离面多高
private func dot(_ a: P3, _ b: P3) -> Double { (a * b).sum() }
/// 两个方向之间转过去
private func turn(_ a: P3, _ b: P3, _ t: Double) -> P3 {
    let w = acos(clamp(dot(a, b), -1, 1)); if w < 1e-3 { return a }
    return w > PI - 0.02 ? unit(a + (b - a) * t) : (a * sin((1 - t) * w) + b * sin(t * w)) / sin(w) }
private let LEGS: [(c: Ch, front: Bool, near: Bool)] = [(.onF, true, true), (.ofF, true, false), (.onH, false, true), (.ofH, false, false), (.onB, false, true), (.ofB, false, false)]
/// 台面前沿的纵深，没有尽头的面没有沿
func lip(_ s: Deck) -> Double? { s.x1 - s.x0 < 1e5 ? s.z + 95 : nil }
/// 一条越过前沿的腿。先抬到沿上搭着，再从沿那里弯下去；上下两节定长。u 走到哪一步，sway 横着晃多少
private func hang(_ l: inout Leg, _ u: Double, _ front: Bool, _ zl: Double, _ F: P2, _ sway: Double) {
    let A = l.A, L1 = front ? RIG.upper : RIG.femur, L2 = front ? RIG.fore - 14 : RIG.tibia - 10, J0 = l.J[0], W0 = front ? l.W : l.J[1], k = clamp(u / 0.5), g = ease(k), d = sin(PI * k) * 26
    // 关节搁在沿上：离肩、胯正好一节骨头，横竖定了，顺着身子的那一份由长度算
    let zj = min(zl + 4, A[1] + L1 * 0.8), hj = PAD, r = max(400, L1 * L1 - sq(zj - A[1]) - sq(hj - A[2])).squareRoot(), J1 = P3(A[0] + sign(F[0]) * r, zj, hj)
    let J = A + turn(unit(J0 - A), unit(J1 - A), g) * lerp(len(J0 - A), len(J1 - A), g)
    let D0 = unit(W0 - J0), Dm = unit(P3(F[0] * 0.5, 0.86, 0.1)), Dd = unit(P3(sin(sway), 0.1, -cos(sway))), v = (u - 0.3) / 0.7
    let D = u < 0.3 ? turn(D0, Dm, ease(u / 0.3)) : turn(Dm, Dd, min(1.12, v < 1 ? pow(v, 1.4) : v))
    var W = J + D * lerp(len(W0 - J0), L2, g); W[2] += d * 0.5
    let P0 = P3(l.foot.x, l.foot.z, l.foot.h + (front ? 40 : 37)), toe0 = P3(l.F[0], l.F[1], 0), droop = unit(D + P3(F[0] * 0.16, 0.1, 0)), Fp = turn(toe0, droop, ease(u / 0.6))
    let foot = front ? W + Fp * 24 : W + D * 40 + Fp * 14, pc = P0 + (foot - P0) * ease(u / 0.35), e = ease((u - 0.15) / 0.5), n = P3(0, lerp(0, 1, e), lerp(1, 0.15, e)), Up = unit(n - Fp * dot(n, Fp))
    l.lay = ease(u / 0.3); l.J = front ? [J] : [J, W]; if front { l.W = W }
    l.foot.x = pc[0]; l.foot.z = pc[1]; l.foot.h = pc[2] - (front ? 40 : 37); l.foot.lock = u < 0.01; l.foot.fr = (Fp, Up); l.foot.over = u; l.bone = P2(len(J - A), len(W - J))
}
/// 一条往后撇开、贴着面伸直的后腿。膝盖先往外打开，小腿再往后蹬直，脚掌翻过来朝上；上下两节定长。S 是这条腿自己那一侧
private func splay(_ l: inout Leg, _ u: Double, _ F: P3, _ S: P3) {
    let A = l.A, dh = A[2] - PAD, r = max(400, sq(RIG.femur) - dh * dh).squareRoot(), out = unit(S - F * 0.8), back = unit(S * 0.5 - F), e = clamp(u), J0 = l.J[0], W0 = l.J[1]
    let J = A + turn(unit(J0 - A), unit(out * r - UP * dh), ease(e / 0.6)) * lerp(len(J0 - A), RIG.femur, e), k = ease((e - 0.2) / 0.8)
    var W = J + turn(turn(unit(W0 - J0), S, min(1, 2 * k)), back, max(0, 2 * k - 1)) * lerp(len(W0 - J0), RIG.tibia, k); W[2] = max(W[2], PAD) + 22 * sin(PI * e)
    let P0 = P3(l.foot.x, l.foot.z, l.foot.h + 37), Fp = turn(turn(P3(l.F[0], l.F[1], 0), S, min(1, 2 * k)), back, max(0, 2 * k - 1)), n = UP * cos(PI * 0.85 * k) + S * sin(PI * 0.85 * k), foot = W + Fp * 72, pc = P0 + (foot - P0) * ease(e / 0.35)
    l.lay = ease(e / 0.3); l.J = [J, W]; l.foot.over = e; l.foot.x = pc[0]; l.foot.z = pc[1]; l.foot.h = pc[2] - 37; l.foot.lock = e < 0.01; l.foot.fr = (Fp, unit(n - Fp * dot(n, Fp))); l.bone = P2(len(J - A), len(W - J))
}
/// 贴着面拖的尾巴：从尾根落到面上，顺着面走，出了台面就垂下去。返回每一节的俯角和水平转角（朝观众为正），画的时候和站着的尾巴按角度过渡，长度不变
private func tailDown(_ p: Pose, _ s: Deck, _ zl: Double?, _ bend: Double) {
    let v = p.v, back = P2(-cos(v.yawP), -sin(v.yawP)), sg = back[0] < 0 ? -1.0 : 1.0 // bend 正的是往观众这边
    var q = P3(p.pelv[0] + back[0] * 92, p.pelv[1] + back[1] * 92, p.pelv[2] + 34), A: [Double] = [], Z: [Double] = [], a = 0.35, off = 0.0; let L = 335 / Double(NT - 1), flick = v.lash * sin(p.t * 9)
    for i in 0..<NT {
        let u = Double(i) / Double(NT - 1), az = sg * (bend * ease(u * 1.1) + flick * 0.5 * u), g = P2(back[0] * cos(az) - back[1] * sin(az), back[1] * cos(az) + back[0] * sin(az)), o = zl.map { max(s.x0 - q[0], q[0] - s.x1, q[1] - $0) } ?? -1
        off = max(off, clamp((o + 14) / 46)); let down = asin(clamp((q[2] - 33) / 64, -0.3, 0.93)); a += (lerp(down, 1.5, off) - a) * 0.55
        let tip = (v.tip * sin(p.t * 8 - u * 2) * 1.1 + flick * 0.5) * pow(u, 4) + off * 0.06 * sin(p.t * 1.3 - u * 2) * u
        A.append(a - tip); Z.append(az); q[0] += g[0] * cos(a) * L; q[1] += g[1] * cos(a) * L; q[2] -= sin(a) * L }
    p.lain = Lain(a: A, z: Z, k: clamp(v.lay))
}
/// brace 的结果：目标、先动的（远侧）和后动的（近侧）、从哪一刻排
private struct Brace { let p: Plan, g: Goal, a: Double, feet: [String]
    func at(_ n: Ch) -> Double { p.at(n, a) }
    /// 排一条轨道，已经在那儿的不动
    func T(_ n: Ch, _ u: Double, _ w: Double, _ v: Double, _ f: Double = 9000) { if abs(p.tr[n].end - v) > 1e-6 { p.tr[n].to(a + u, a + w, v, f) } }
    /// 把一只没踩到位的脚挪过去，返回挪完的时刻
    func step(_ f: Foot, _ u: Double, _ D: Double, _ h: Double, _ gap: Double = 0) -> Double { let q = p.lastStep(f).q, r = g.feet[f]!; return Foundation.hypot(q[0] - r[0], q[1] - r[1]) > 26 ? p.stepSafe(f, a + u, D, r, h) - a + gap : u } }
extension Plan {
    // 求完站着的骨架以后，把压低、侧倾、越过沿的那几样算进去
    func layDown(_ o: Pose, _ t: Double) {
        let v = o.v, right = cos(v.yawC) > 0, s = placeAt(t).deck, zl = lip(s)
        for f in FEET { // near：朝右时近侧是右边的脚
            let h = f.front, w = (h ? v.turnC : v.turnP) * v.lay, c = h ? o.chest : o.pelv, F = o[f].F, F3 = P3(F[0], F[1], 0), S = P3(-F[1], F[0], 0), q = o[f].A - c, k = dot(q, F3), a = dot(q, S), b = q[2]
            o[f].A = c + F3 * k + S * (a * cos(w) - b * sin(w)) + P3(0, 0, a * sin(w) + b * cos(w)) }
        for (c, near) in [(Ch.onB, true), (.ofB, false)] where v[c] > 0.002 { let f: Foot = near != right ? .LH : .RH, F = up3(o[f].F), S = P3(-F[1], F[0], 0) * (f.left ? -1 : 1), roll = ease(abs(v.turnP) - 0.3); splay(&o[f], v[c], F, near ? S : S * (1 - 2 * roll)) } // 侧躺着：两条后腿都搭在肚皮这一侧
        if let zl { for (c, front, near) in LEGS.prefix(4) { let u = v[c]; if u > 0.002 {
            let left = near != right, f: Foot = front ? (left ? .LF : .RF) : (left ? .LH : .RH), F = o[f].F, sway = 0.9 * (at(c, t - 0.06) - u) + 0.035 * sin(t * 1.4 + (near ? 0 : 1.7)) * clamp(u) + 0.3 * v.jig * sin(t * 25 + (near ? 1 : 0))
            hang(&o[f], u, front, zl, F, sway) } } }
        tailDown(o, s, zl, v.wag)
        // 下巴不陷进面里
        let lo = o.head[2] + v.hdy - 119, over = s.x1 - s.x0 < 1e5 ? max(o.head[0] - s.x1, s.x0 - o.head[0]) : -1; o.v.hdy -= over < 0 ? min(0, lo) * v.lay : 0
    }
    // 这块面够不够长，趴得下
    func bedFits(_ s: Deck, _ pose: String) -> Bool {
        let x = deck
        deck = s
        let w = s.x1 - s.x0
        let a = fit(-1000000000, 1, berth(pose))
        let b = fit(1000000000, 1, berth(pose))
        deck = x
        return w < 100000 && b > a
    }
    func bed() -> Bool {
        return goal != nil && POSE[goal.pose].bed
    }
    // 还趴着多少：0 站着，1 趴实了
    func sunk(_ t: Double) -> Double {
        return clamp(max(at(.lay, t), abs(at(.turnC, t)) * 3, abs(at(.turnP, t)) * 3, max(at(.onF, t), at(.ofF, t), at(.onH, t), at(.ofH, t))))
    }
    // 下去和起来都要的：身子的位置和朝向先归位
    private func brace(_ a: Double) -> Brace {
        let g = goal!, d = dir, y = POSE[g.pose].yaw ?? 0.3, yaw = d < 0 ? PI - y : y, B = Brace(p: self, g: g, a: a, feet: d < 0 ? ["R", "L"] : ["L", "R"])
        for (n, v) in [(Ch.x, g.x), (.z, g.z), (.yawC, yaw), (.yawP, yaw), (.yawH, d < 0 ? PI : 0.0)] { B.T(n, 0, 0.5, v) }
        return B
    }
    // 趴下去。中途被接手时从眼下的样子接着往下，已经到位的不再动
    @discardableResult func sinkTo(_ a: Double) -> Double {
        let B = brace(a), g = B.g, feet = B.feet, at = B.at
        let S = clamp((at(.hC) - g.hC) / 110)
        let P = clamp((at(.hP) - g.hP) / 120)
        let legs = LEGS.map { $0.c }.filter { abs(at($0) - g[$0]) > 0.02 }
        let under = POSE[g.pose].fore != nil
        let lean = 0.3
        var s = 0.0
        for h in S > 0.5 && !(under) ? feet : [] {
            s = B.step(Foot(h + "F"), s, 0.24, 24, -0.06)
        }
        // 站不正的脚先摆好
        let b = s + 0.3 * S
        for n in [Ch.w, .sit, .arch] {
            B.T(n, 0, 0.5, 0)
        }
        B.T(.h, 0.2, 1, g.h)
        // 前身：先慢后快压下去，胸贴住以后沉一下再弹回来
        if S > 0.02 {
            let e = b + 0.3 + 0.5 * S
            B.T(.hC, b, e, g.hC - 5)
            B.T(.hC, e, e + 0.28, g.hC)
            B.T(.cmp, b, e, 17)
            // 前低后高，脊柱斜着：两头横着靠近一点，骨头才不用拉长
            B.T(.headU, b, e, max(g.headU, 74))
            B.T(.headF, b, e, lerp(78, g.headF, 0.6))
        }
        // 后身：晚一拍，往一侧歪着落
        var c = b + 0.1 + 0.42 * S
        for h in feet {
            c = B.step(Foot(h + "H"), c, 0.2, 20, 0.02)
        }
        // 一只踩实了再动另一只
        let e = c + 0.3 + 0.42 * P
        if P > 0.02 {
            B.T(.hP, c, e, g.hP - 6)
            B.T(.hP, e, e + 0.3, g.hP)
            B.T(.cmp, c, e - 0.16, g.cmp)
            B.T(.turnP, c - 0.06, e - 0.1, g[.turnP] + 0.12 * lean)
        }
        B.T(.turnP, e - 0.1, e + 0.4, g[.turnP])
        B.T(.tail, c, e, 0)
        B.T(.lay, b + 0.25, e + 0.25, 1)
        B.T(.wag, c, e + 0.5, g[.wag])
        // 腿：身子先往另一侧让开重量，腿抬过沿，松掉，自己落下去晃两下
        var q = e + (P > 0.02 ? 0.2 : 0.05)
        if !legs.isEmpty {
            B.T(.turnC, q - 0.16, q + 0.2, g[.turnC] - 0.16)
            for (i, n) in legs.enumerated() {
                let v = g[n]
                let u = at(n)
                let z = q + 0.1 + 0.3 * Double(i)
                if v > u {
                    B.T(n, z, z + 0.34, max(u, 0.46))
                    B.T(n, z + 0.34, z + 0.66, 1.1, inn)
                    B.T(n, z + 0.66, z + 0.96, 0.95)
                    B.T(n, z + 0.96, z + 1.3, v)
                } else {
                    B.T(n, z, z + 0.5, v)
                }
            }
            q += 0.3 * Double(legs.count) + 0.3
        }
        B.T(.turnC, q - 0.1, q + 0.45, g[.turnC])
        // 头：一直抬着看，最后才放下
        for h in under ? feet : [] {
            q = B.step(Foot(h + "F"), q, 0.26, 10)
        }
        // 胸贴住了，再把前爪一只只收到底下
        let m = q + (!legs.isEmpty ? 0.15 : -0.1)
        B.T(.headU, m, m + 0.7, g.headU)
        B.T(.headF, m, m + 0.7, g.headF)
        for n in [Ch.roll, .pit, .hdx, .hdy, .hy, .nod, .ey, .squint] {
            B.T(n, m, m + 0.75, g[n])
        }
        B.T(.blink, m - 0.2, m + 0.9, g.blink)
        return a + m + 0.75
    }
    // 起来
    @discardableResult func riseFrom(_ a: Double) -> Double {
        let B = brace(a), g = B.g, feet = B.feet, at = B.at
        let k = tr
        let S = clamp((240 - at(.hC)) / 110)
        let O = OVER.map(at).max()!
        let legs = LEGS.map { $0.c }.reversed().filter { at($0) > 0.02 || k[$0].end > 0.02 }
        B.T(.blink, 0.04, 0.34, 0)
        B.T(.h, 0, 0.5, g.h)
        B.T(.headU, 0, 0.5, 104)
        B.T(.headF, 0.1, 0.6, 84)
        for n in [Ch.roll, .pit, .hdx, .hdy, .hy, .nod, .ey, .squint] {
            B.T(n, 0, 0.45, 0)
        }
        var q = O > 0.02 ? 0.22 : 0.06
        for (i, n) in legs.enumerated() {
            let z = q + 0.16 * Double(i)
            if abs(at(.turnC)) < 0.5 {
                B.T(.turnC, z - 0.1, z + 0.16, -0.14)
            }
            B.T(n, z, z + 0.3 * min(1, at(n) + 0.3), min(at(n), 0.44), out)
            B.T(n, z + 0.3 * min(1, at(n) + 0.3), z + 0.62, 0)
        }
        q += legs.isEmpty ? 0 : 0.34 + 0.16 * Double(legs.count)
        B.T(.turnC, q - 0.1, q + 0.4, 0)
        let c = q + 0.05
        let e = c + 0.25 + 0.45 * S
        B.T(.hC, c, e, 264)
        B.T(.hC, e, e + 0.35, g.hC)
        B.T(.headU, c + 0.1, e + 0.2, g.headU)
        B.T(.headF, c + 0.1, e + 0.2, g.headF)
        let p = c + 0.3 * S
        let f = p + 0.25 + 0.45 * S
        var h = p - 0.1
        for f in feet.reversed() {
            h = B.step(Foot(f + "H"), h, 0.22, 22)
        }
        B.T(.turnP, p - 0.1, f, 0)
        B.T(.hP, p, f, 270)
        B.T(.hP, f, f + 0.3, g.hP)
        B.T(.lay, c, f, 0)
        B.T(.wag, c, f, 0)
        B.T(.tail, p, f + 0.2, g.tail)
        B.T(.cmp, c, e, 10)
        B.T(.cmp, p + 0.1, f, g.cmp)
        return a + f + 0.1
    }
    // 趴到台边的一个姿势：先站着走到放得下的地方，再趴。已经趴在台边的，就地换
    @discardableResult func overhang(_ to: String, _ q: Ask = Ask()) -> Plan {
        if !bed() {
            go("stand")
            t = max(t, or(moveTill, 0))
            let s = deck
            let d = or(q.side, dir)
            let n = POSE[to].tip0
            let x = truthy(n) ? (d > 0 ? s.x1 : s.x0) - d * n! : fit(goal.x, d, berth(to))
            if abs(x - goal.x) > 24 || d != dir {
                stroll(Ask(x: x, face: d))
            }
            goalNow()
            key(.ey, t, [[0.08, 9, out], [0.9, 7], [1.1, 0]]).key(.nod, t, [[0.2, 0.5], [0.5, 0]])
            t += 0.25
        }
        return go(to)
    }
}
