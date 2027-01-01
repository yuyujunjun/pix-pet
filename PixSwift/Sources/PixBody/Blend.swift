// 从一个样子接到另一个样子：从半路接手、换姿势、脚步错开、整体拉快拉慢。只动轨道，什么时候接由身体说
import Foundation
private let C3 = cos(0.3), NAPDIFF: [Ch] = [.flop, .limp, .ring, .n0, .f0, .tuck], BEDS = POSES.filter { POSE[$0].bed }
private func like(_ k: Tracks, _ L: [String], _ by: [Ch]) -> String { // 靠这几条认出是哪种姿势
    var best = L[0], m = Double.infinity; for n in L { var s = 0.0; for c in by { s += abs(POSE[n][c] - k[c].end) }; if s < m { m = s; best = n } }; return best }
let HOLDS: [Ch] = [.nx, .ny, .nr, .fx, .fy, .fr]
/// 抬着爪子的姿势，爪子搭在哪也算姿势的一部分
func HOLD(_ g: Goal) -> [Ch] { HOLDS.filter { g.ch[$0] != nil } }

extension Plan {
    /// 从轨道末值读出：演完手头的计划后是什么姿势、在哪里
    func goalNow() {
        let k = tr, d = dir, lo = k.w.end > 0.5
        let pose = k.lay.end > 0.5 ? like(k, BEDS, OVER + [.blink, .turnP]) : lo ? (k.h.end < -0.1 ? "flat" : k.blink.end > 0.6 && k.h.end < 0.25 ? like(k, NAPS, NAPDIFF) : like(k, LYING, NAPDIFF)) : k.sit.end > 0.5 ? "sit" : "stand"
        let q = Goal(POSE[pose], pose: pose, m: -d, z: k.z.end); q.x = k.x.end; for f in FEET { q.feet[f] = lastStep(f).q }
        q.pel = q.x - d * (148 - q.cmp) * C3; moveTill = t; goal = q }
    /// 接手：从 T 时刻的姿势和速度接过去，没做完的换姿势照样走完
    @discardableResult func take(_ T: Double) -> Plan {
        if goal == nil { goalNow() }; anew(T); let g = goal!, k = tr, d = dir; cutAt(T, true); dir = d
        poseTo(T, max(clamp((moveTill ?? T) - T, 0.4, 1.6), 1.1 * abs(cos(at(.yawC, T)) - d * C3)), Ask(keepEyes: true))
        for n in ZERO + HOLD(g) where abs(k[n].end - g[n]) > 1e-6 { k[n].to(T, T + (n == .tailF ? 0.6 : 0.3), g[n]) }
        if nook != nil { k.tailIn.to(T, T + 0.5, g.pose == "stand" ? 1 : 0) }
        k.blink.to(T, T + (min(at(.blink, T - 0.15), at(.blink, T)) > 0.35 ? 0.8 : 0.18), g.blink) // 一直半闭着的慢慢来：接着睡就顺势合上，不先睁圆
        for q in k.all { let e = q.ep.count - 1; if q.ep[e].t == T { for i in q.ep[e].s.indices { q.ep[e].s[i].back = true } } } // 只是回到平常的样子，动作要用这条轨道就让开
        return self }
    /// 路才走了个头、跳还没起就被打断：目标还在远处，改成就在这里站好，不滑过去
    func anew(_ T: Double) {
        let g = goal!, x = at(.x, T), lie = refs.last { $0.t <= T } ?? refs[0], P = POSE[g.pose]
        let turning = flip.map { T < $0 } ?? false // 转半圈转到一半：目标还朝着另一边，按此刻的朝向重新定
        let unlain = at(.w, T) < 0.05 && P.w == 1 && (lie.m != g.m || abs(lie.x - g.x) > 1), unsunk = P.bed && sunk(T) < 0.02 && at(.hC, T) > 200 && abs(g.x - x) > 24 // 说好了去那边趴，还站着就改主意
        flip = nil; if !(turning || unlain || unsunk) && ((g.pose != "stand" && g.pose != "sit") || (Foundation.hypot(g.x - x, g.z - at(.z, T)) < 130 && dir2(T) == -g.m)) { return }
        if at(.w, T) > 0.5 { let r = refs.last { $0.t <= T } ?? refs[0], q = Goal(POSE.lie, pose: "lie", m: r.m, z: r.z); q.x = r.x; q.pel = r.x + r.m * 148 * C3; dir = -r.m; for f in FEET { q.feet[f] = refFoot(f, r.x, r.m, r.z) }; goal = q; moveTill = T + 0.6; return } // 还没站起来：趴回原处
        dir = dir2(T); let d = dir, F = P2(d * C3, sin(0.3)), S = P2(-d * sin(0.3), C3), q = Goal(POSE.stand, pose: "stand", m: -d, z: at(.z, T)); q.x = x + clamp((x - at(.x, T - 0.02)) * 6, -40, 40); q.pel = q.x - d * 148 * C3
        for f in FEET { let l = f.left == (d < 0) ? 56.0 : -56.0, c = foot(f, T), std = P2(q.x, q.z) + F * (f.front ? 162 : -140) + S * l; q.feet[f] = c.lock && Foundation.hypot(c.x - std[0], c.z - std[1]) < 45 ? P2(c.x, c.z) : std }
        goal = q; moveTill = T + 0.5 }
    /// 换姿势的步子和抬爪由不同动作排，合在一起时逐件错开：站着、坐着任何时刻最多两只脚离地
    func steady(_ T: Double) {
        if jumps.contains(where: { $0.b > T }) { return }
        let H = 1.0 / 60; var N = Int(ceil((t + 1 - T) / H)); if tr.w.end > 0.5 { var i = 0; while i < N && at(.w, T + Double(i) * H) < 0.55 { i += 1 }; N = i } // 趴下以后不用脚撑
        if N < 2 { return }
        struct Item { var f: Foot, s: Step? = nil, n: Ch? = nil, a: Double, b: Double }
        var air = PerFoot { _ in [Bool](repeating: false, count: N + 1) }, items: [Item] = []
        func idx(_ t: Double) -> Int { Int(clamp(floor((t - T) / H + 1e-6), 0, Double(N))) }; func upTo(_ t: Double) -> Int { Int(clamp(ceil((t - T) / H - 1e-6) + 1, 0, Double(N + 1))) }
        func fill(_ f: Foot, _ a: Int, _ b: Int) { if a < b { for i in a..<b { air[f][i] = true } } }
        for f in FEET { for s in steps[f] where s.b > T && s.swing == nil && !s.slide { if s.a <= T { fill(f, 0, upTo(s.b)) } else if s.a < T + Double(N) * H { items.append(Item(f: f, s: s, a: s.a, b: s.b)) } } }
        let paws: [(Ch, Foot)] = dir < 0 ? [(.n0, .LF), (.f0, .RF), (.k0, .LH)] : [(.n0, .RF), (.f0, .LF), (.k0, .RH)]
        for (n, f) in paws { var a = -1; for i in 0...(N + 1) { let on = i <= N && at(n, T + Double(i) * H) > 0.002; if on && a < 0 { a = i }; if !on && a >= 0 { if a == 0 { fill(f, 0, min(i, N + 1)) } else { items.append(Item(f: f, n: n, a: T + Double(a - 1) * H, b: T + Double(i) * H)) }; a = -1 } } }
        items = items.enumerated().sorted { ($0.element.a, $0.offset) < ($1.element.a, $1.offset) }.map { $0.element }; var last: [Foot: Double] = [:]
        for q in items { let D = q.b - q.a
            func ok(_ a: Double) -> Bool { var i = idx(a); let e = upTo(q.n != nil ? q.b : a + D); while i < e { if i <= N { var c = 0; for g in FEET where g != q.f && air[g][i] { c += 1 }; if c > 1 { return false } }; i += 1 }; return true }
            var a = q.n != nil ? q.a : max(q.a, last[q.f] ?? 0); let a0 = a, lim = a + 2; while a < lim && !ok(a) { a += H }; if a >= lim { a = a0 }; fill(q.f, idx(a), upTo(q.n != nil ? q.b : a + D))
            if let s = q.s { s.a = a; s.b = a + D; last[q.f] = s.b }
            else if let n = q.n, a > q.a + H / 2 { var z = a; let k = tr[n], e = k.ep.count - 1, S = k.ep[e].s
                for i in S.indices.filter({ S[$0].b > q.a && S[$0].a < q.b }).sorted(by: { (S[$0].a, $0) < (S[$1].a, $1) }) { if S[i].a >= z { break }; let L = S[i].b - S[i].a; k.ep[e].s[i].a = z; k.ep[e].s[i].b = max(S[i].b, z + min(L, 0.22)); z = k.ep[e].s[i].b } } } }
    /// 坐着、坐到一半时换成另一个姿势，坐得越浅越快
    @discardableResult func turnInto(_ pose: String, _ T: Double) -> Plan {
        if bed() || sunk(T) > 0.02 { take(T); t = T; return go(pose) }
        do { let g = goal!, X = fit(at(.x, T), dir, isLow() ? "low" : g.pose), dx = X - g.x; if abs(dx) > 130 { let q = Goal(POSE[g.pose], pose: g.pose, m: g.m, z: g.z); q.ch = g.ch; q.fromLow = g.fromLow; q.x = X; q.pel = g.pel + dx; for f in FEET { q.feet[f] = g.feet[f]! + P2(dx, 0) }; goal = q } } // 正走着就被换掉：就在眼下这里换，身子不硬拽过去
        let D = lerp(0.6, 1.1, clamp(at(.sit, T))); if goal.pose == pose { poseTo(T, D); tr.blink.to(T, T + 0.3, goal.blink); st("起身", T, T + D); t = T + D; moveTill = t; return self }
        t = T; moveTill = T; return go(pose, D) }
    /// 坐着或趴着也能做的张望
    @discardableResult func around() -> Plan {
        let a = t, d = dir
        key(.ex, a, [[0.07, -d * 11, out], [0.5, -d * 5], [1.2, -d * 4], [1.28, d * 11, out], [1.8, d * 4], [2.3, 0]]); key(.ey, a, [[0.07, -3], [1.2, -3], [1.3, 2], [2.3, 0]])
        key(.gx, a, [[0.06, 0], [0.4, -d * 21], [1.25, -d * 21], [1.65, d * 22], [2.15, d * 22], [2.6, 0]]); key(.hdy, a, [[0.12, 10, out], [0.4, 16], [1.2, 12], [1.45, 0], [1.7, 16], [2.6, 0]]); key(.roll, a, [[0.4, 4], [1.2, 4], [1.7, -5], [2.2, -5], [2.6, 0]])
        tw(a, 0.1, d > 0 ? 0 : 1, 0.8); tw(a, 1.35, 2, 0.5); bl(a, 1.26); return done("张望", a, 2.7) }
    /// 犹豫的前奏：看过去、看别处、再看过去，重心前后挪一下，然后才动。返回用掉的秒数
    @discardableResult func waver(_ T: Double, _ h: Double, _ s: Double) -> Double {
        let k = tr, D = 0.45 + 0.95 * h, d = dir, up = goal != nil && goal.pose == "stand" && !isLow()
        k.ex.to(T, T + 0.07, s * 11).to(T + 0.42 * D, T + 0.42 * D + 0.07, -s * 9).to(T + 0.8 * D, T + 0.8 * D + 0.07, s * 10).to(T + D + 0.1, T + D + 0.25, 0)
        let g = k.gx.end; k.gx.to(T + 0.06, T + 0.3 * D + 0.06, g + s * 18 * h).to(T + 0.45 * D, T + 0.72 * D, g - s * 12 * h).to(T + 0.84 * D, T + D + 0.2, 0); k.hdy.to(T, T + 0.3 * D, -10 * h).to(T + 0.5 * D, T + D, 0)
        if up { let x = k.x.end, c = k.hC.end; k.x.to(T + 0.1 * D, T + 0.42 * D, x + d * 20 * h).to(T + 0.48 * D, T + 0.85 * D, x - d * 9 * h).to(T + 0.85 * D, T + 1.2 * D, x); k.hC.to(T + 0.1 * D, T + 0.42 * D, c - 9 * h).to(T + 0.5 * D, T + 0.9 * D, c) }
        twitch(T + 0.5 * D, s > 0 ? 0 : 1, 0.7); st("犹豫", T, T + D); t = T + D; return D }
    /// 自带动作的快慢和强弱：把 T 之后排好的一切整体拉伸，中途的起伏按 k 放大缩小，终点不变
    func warp(_ T: Double, _ v: Double, _ k: Double) {
        if jumps.contains(where: { $0.b > T }) { return }
        let e = 1e-6, amp: Set<Ch> = [.headU, .headF, .tilt, .gx, .look, .nod, .arch, .tail, .hC, .hP, .ey, .hdy, .hdx, .roll]; func W(_ t: Double) -> Double { T + (t - T) / v }
        for n in tr.keys { let q = tr[n]; for i in q.ep.indices { var E = q.ep[i]; let L = E.s.indices.filter { E.s[$0].a >= T - e }; if E.t > T + e { E.t = W(E.t); E.d /= v; E.vel *= v } // 中途另起的一截也跟着挪，不然轨道和它的起点对不上
            if k != 1 && amp.contains(n) && L.count > 1 { let c = clamp(k, 0.6, 1.25); var z = 0.0; for j in L { z += E.s[j].dv }; var p = 0.0, r0 = 0.0; for (i, j) in L.enumerated() { p += E.s[j].dv; let r = i == L.count - 1 ? z : z + (p - z) * c; if E.s[j].ys == nil { E.s[j].dv = r - r0; r0 = r } else { r0 = p } } }
            for j in L { E.s[j].a = W(E.s[j].a); E.s[j].b = W(E.s[j].b); if E.s[j].dt != 0 { E.s[j].dt /= v } }; q.ep[i] = E } }
        for f in FEET { for s in steps[f] where s.a >= T - e { s.a = W(s.a); s.b = W(s.b) } }
        for i in states.indices { if states[i].a >= T - e { states[i].a = W(states[i].a); states[i].b = W(states[i].b); states[i].till = W(states[i].till) } else if states[i].b > T { states[i].b = W(states[i].b) } }
        for i in locks.indices where locks[i].a >= T - e { locks[i].a = W(locks[i].a); locks[i].b = W(locks[i].b) }; for i in earTw.indices where earTw[i].t > T { earTw[i].t = W(earTw[i].t) }
        if var B = wantBall { B.a = W(B.a); B.open = B.open.map(W); for i in B.hits.indices { B.hits[i][0] /= v }; B.pin = B.pin?.map(W); B.carry = B.carry?.map(W); wantBall = B } // 触球的时间和爪子一起变
        for q in looks where q.a >= T - e && q.e < 1e8 { q.a = W(q.a); q.e = W(q.e); if q.slow != 0 { q.slow = W(q.slow) } }; t = W(t) }
    /// 走着的时候精神一点、蔫一点：尾巴和头抬高 k 成
    func perk(_ a: Double, _ D: Double, _ k: Double) { lay(.tail, a, [[0.5, 0.45 * k], [D - 0.6, 0.45 * k], [D, 0]]); lay(.headU, a, [[0.4, 26 * k], [D - 0.6, 26 * k], [D, 0]]) }
}
