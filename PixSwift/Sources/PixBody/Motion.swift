// 弧线行走。先画身体要走的弧线，再定速度，最后排落脚点。胸和胯都落在同一条弧线上，脊柱自然弯成弧。
// 需要转身时没有单独的转身动作，它就是路线上的一段弯
import Foundation
private let DS = 4.0, DT = 1.0 / 60, LEAD = 46.0, ZMAX = 300.0, ACC = 300.0, TACC = 800.0 // LEAD：胸胯各离弧线中点多远取朝向；TACC：弯里的加减速
private let ORDER: [Foot] = [.LH, .LF, .RH, .RF], NAV: [Ch] = [.x, .z, .yawC, .yawP, .yawH, .look]
private func crab(_ th: Double) -> Double { 0.2 * cos(th) } // 身体略朝观众，看得清四条腿
let TIGHT = 420.0 // 能走动的范围比这还窄，就直着挪步、原地转身
/// 走法，一行一种，执行里没有走法的名字。v 速度；T 步频快慢；lift 抬脚高低；bob 每步起伏；stops 途中停几次、停什么、隔多远（格，一格 4）；pose 全程叠加的姿态；as 对外的英文名
struct Walk { var v: Double, `as`: String, T = 1.0, lift = 1.0, bob = 0.0, n = 1.0, kinds: [String]? = nil, gap: P2 = P2(95, 60), pose: [Ch: Double] = [:] }
let WALKS: [String: Walk] = [
    "慢走": Walk(v: 115, as: "slow"), "行走": Walk(v: 195, as: "walk"), "快走": Walk(v: 267, as: "fast", n: 0),
    "轻快走": Walk(v: 238, as: "brisk", T: 0.8, lift: 2.3, bob: 17, n: 0, pose: [.tail: 1, .headU: 40, .headF: -10, .hC: 16, .hP: 4, .flatA: -0.2, .flatB: -0.2]),
    "懒洋洋": Walk(v: 104, as: "lazy", T: 1.2, lift: 0.5, bob: 7, n: 0, pose: [.tail: -0.75, .headU: -62, .headF: 16, .hC: -20, .hP: -6, .flatA: 0.22, .flatB: 0.22, .squint: 0.3]),
    "好奇走": Walk(v: 165, as: "curious", n: 9, kinds: ["顿"], gap: P2(58, 44), pose: [.tail: 0.2, .headU: -48, .headF: 66, .hC: -14, .flatA: -0.32, .flatB: -0.32, .tip: 0.5, .pup: 0.3]),
    "领路": Walk(v: 226, as: "lead", T: 0.84, lift: 2, bob: 13, n: 9, kinds: ["回头"], gap: P2(74, 34), pose: [.tail: 0.95, .headU: 34, .headF: -8, .hC: 12, .flatA: -0.2, .flatB: -0.2, .tip: 0.4, .whisk: 0.5]),
    "叼着走": Walk(v: 232, as: "carry", T: 0.82, lift: 1.7, bob: 12, n: 0, pose: [.tail: 0.8, .headU: 46, .headF: -6, .hC: 12, .flatA: -0.12, .flatB: -0.12]),
    "潜行": Walk(v: 63, as: "sneak", n: 0, pose: [.hC: -52, .hP: -34, .headU: -48, .headF: 14, .tail: -0.62, .flatA: -0.15, .flatB: -0.15, .pup: 0.6, .lash: 0.15])]
/// 走法的名字，中英文都认；不认识返回 nil
func paceOf(_ n: String) -> String? { WALKS[n] != nil ? n : WALKS.first { $0.value.as == n }?.key }
private let STOPS: [String: (Double, Double, String)] = ["张望": (1.5, 2.3, "停步张望"), "嗅闻": (1.6, 2.2, "嗅闻"), "顿": (0.4, 0.75, "顿一下"), "回头": (0.7, 0.95, "回头看你跟没跟上")] // 停多久、叫什么
private func bump2(_ u: Double) -> Double { if u <= 0 || u >= 1 { return 0 }; let s = sin(PI * pow(u, 0.75)); return s * s } // 快起慢收
private func samp(_ a: [Double], _ q0: Double) -> Double { if a.count < 2 { return a[0] }; let q = clamp(q0, 0, Double(a.count - 1)), i = min(a.count - 2, Int(q)); return lerp(a[i], a[i + 1], q - Double(i)) }

// ---------- 转身的节奏 ----------
// 弧线只给出胸、胯各要转多少；什么时候转、转多快由这里决定：胸分两拍（领路前爪落地接住，再推第二拍），胯先被脊柱带一点，然后被后腿一次蹬过来，略过头再收
private func bell(_ u: Double, _ c: Double, _ h: Double) -> Double { let z = clamp((u - c + h) / (2 * h)); return z - sin(2 * PI * z) / (2 * PI) } // 一次发力的累计量，速度从 0 起到 0 止
private func chestU(_ u: Double, _ k: Double) -> Double { lerp(bell(u, 0.5, 0.5), 0.44 * bell(u, 0.31, 0.31) + 0.56 * bell(u, 0.69, 0.31), k) }
private func hipU(_ u: Double, _ k: Double, _ ov: Double) -> Double { lerp(bell(u, 0.4, 0.4), 0.2 * bell(u, 0.24, 0.24) + 0.8 * bell(u, 0.52, 0.35), k) + ov * (bell(u, 0.55, 0.3) - bell(u, 0.86, 0.14)) }
private struct Run { var a: Int, b: Int, g: Double, d = 0.0 }
private func runs(_ y: [Double]) -> [Run] { // 找出每一段连续的转动
    var r: [Run] = [], c: Run?; for i in 1..<y.count { let w = (y[i] - y[i - 1]) / DT
        if abs(w) > 0.3 && (c == nil || sign(w) == c!.g) { if c == nil { c = Run(a: i - 1, b: i, g: sign(w)) }; c!.b = i } else if let q = c, i - q.b > 5 || abs(w) > 0.3 { r.append(q); c = abs(w) > 0.3 ? Run(a: i - 1, b: i, g: sign(w)) : nil } }
    if let c { r.append(c) }; return r.map { var q = $0; q.d = y[q.b] - y[q.a]; return q }.filter { abs($0.d) > 0.6 } }
private struct Turn { var a: Double, b: Double, h: Double, e: Double, g: Double, d: Double }
private func perform(_ yC: inout [Double], _ yP: inout [Double], _ rest: Bool) -> [Turn] {
    let A = runs(yC), C0 = yC, P0 = yP; var B = runs(yP), turns: [Turn] = []
    for a in A { let j = B.firstIndex { $0.g == a.g && $0.b > a.a && $0.a < a.b + 50 }, b = j.map { B.remove(at: $0) }, k = clamp((abs(a.d) - 1.3) / 0.9), dur = clamp(0.36 + 0.27 * abs(a.d), 0.5, 1.2) * (rest ? 1 : 1.25), aT = Double(a.a) * DT, mid = Double(a.a + a.b) / 2 * DT
        let c0 = max(rest && a.a < 12 ? 0.2 : aT, lerp(aT, mid - dur / 2, rest || a.a > 30 ? 0.6 : 0)), h0 = c0 + 0.15 * dur, durP = dur * 1.18, ov = 0.16 * clamp(abs(a.d) / 2.6)
        for i in yC.indices { let t = Double(i) * DT; yC[i] += a.d * chestU((t - c0) / dur, k) - (C0[min(a.b, max(a.a, i))] - C0[a.a]); if let b { yP[i] += b.d * hipU((t - h0) / durP, k, ov / abs(b.d)) - (P0[min(b.b, max(b.a, i))] - P0[b.a]) } }
        turns.append(Turn(a: c0, b: c0 + dur, h: h0, e: h0 + durP, g: a.g, d: abs(a.d))) }
    return turns }
/// 一只脚承重多少：抬起前先卸重，落地后才接住
private func load(_ L: [Step], _ c: Double) -> Double { var r = 1.0; for q in L { if q.b < c - 0.3 || q.a > c + 0.3 { continue }; r = min(r, 1 - ease((c - q.a + 0.15) / 0.17) * (1 - ease((c - q.b + 0.02) / 0.17))) }; return r }

/// 路线几何：转弯率有上限且渐入渐出。永远从正面一侧转过去（没有背面造型）
private struct Route { var X: [Double], Z: [Double], TH: [Double], KA: [Double], RR: [Double] }
struct NavAt { var x: Double, z: Double, th: Double, ka: Double, v: Double, ph: Double }
private func route(_ st: NavAt, _ goals: [Ask], _ RT: Double, _ room: P2) -> Route {
    var x = st.x, z = st.z, th = st.th, ka = st.ka, R0 = RT, o = Route(X: [st.x], Z: [st.z], TH: [st.th], KA: [st.ka], RR: [RT])
    func go(_ face: Double, _ lat: () -> Double, _ stop: (Int, Double) -> Bool) { let c = cos(th), R = clamp(min((ZMAX + 60 - z) / 2.3, c > 0.1 ? (room[1] + 130 - x) / 1.6 : c < -0.1 ? (x - room[0] + 220) / 1.6 : R0), 48, R0) // 越靠近观众或可走范围的边，弯越小
        for i in 0..<1200 { let psi = lat(), want = face > 0 ? psi : PI - psi, kd = clamp((want - th) / 36, -1 / R, 1 / R); ka += (kd - ka) * DS / 16; th += ka * DS; x += cos(th) * DS; z += sin(th) * DS; o.X.append(x); o.Z.append(z); o.TH.append(th); o.KA.append(ka); o.RR.append(R); if stop(i, want) { return } } }
    var list = goals, again = 0, n = 0
    while n < list.count { let g = list[n]; n += 1
        let now = cos(th) > 0 ? 1.0 : -1.0, f = g.brake != nil ? or(g.away, cos(th + ka * 90) > 0 ? 1 : -1) : or(g.face, or(sign((g.x ?? 0) - x), now))
        R0 = abs(ka) > 0.006 ? 50 : f != now ? clamp((ZMAX - z) / 2.3, 50, RT) : RT // 转到一半又反向就近乎原地拧回去；靠观众近时先试着转小弯，实在没地方才往里走
        if f != now && g.brake == nil && z > ZMAX - R0 * (1.3 + abs(cos(th))) { let need = ZMAX - 2.3 * R0; go(now, { -0.55 }, { _, _ in z <= need || (now < 0 ? x < room[0] : x > room[1]) }) } // 靠观众太近，先往里走一点再转
        let x0 = x, z0 = z, zt = g.brake != nil ? z : g.z ?? (z > 40 ? 10 : z < -110 ? -90 : z); _ = (x0, z0)
        go(f, { clamp((zt - z) / 170, -0.38 - 0.25 * clamp((z - 170) / 80), 0.38) }, { i, want in if let b = g.brake { return Double(i) * DS > b && abs(th - (f > 0 ? 0 : PI)) < 0.2 }; return (x - g.x!) * f >= 0 && (g.via || abs(th - want) < 0.2) })
        if !g.via && g.brake == nil && !truthy(g.face) && abs(x - g.x!) > 70 { again += 1; if again <= 2 { list.append(g); continue } } // 冲过了头：绕回来，不谎报到达
        if g.exact && o.X.count > 40 { let c = o.X.count, e = zt - z, k = min(c - 1, 110); for i in (c - k)..<c { o.Z[i] += e * ease(Double(i - c + k + 1) / Double(k)) }; z = zt } }
    return o }

extension Plan {
    /// 路线上某一刻的运动状态，改道时从这里继续
    func navAt(_ t: Double) -> NavAt {
        let y = at(.yawC, t); if let r = running(t), t >= r.tA { return NavAt(x: at(.x, t), z: at(.z, t), th: r.d > 0 ? 0 : PI, ka: 0, v: abs(tr.x.rate(t, 1e-3)), ph: phase) }
        if let n = nav, t < n.t1, t >= n.t0 { let q = (t - n.t0) / DT; return NavAt(x: at(.x, t), z: at(.z, t), th: samp(n.th, q), ka: samp(n.ka, q), v: samp(n.v, q), ph: samp(n.ph, q)) }
        var th = y; for _ in 0..<6 { th = y - crab(th) }; return NavAt(x: at(.x, t), z: at(.z, t), th: th, ka: 0, v: 0, ph: phase) }

    /// goals：先后经过哪里（x z via face exact brake away）；o.end：到达后的动作；o.events：途中停顿个数上限；o.pace 走法
    @discardableResult func travel(_ goals0: [Ask], _ o: Ask = Ask()) -> Plan {
        var goals = (extra.bend?(goals0) ?? goals0).map { q in var g = q; if lip(deck) != nil { g.z = deck.z }; return g }, st = navAt(t); let k = tr, t0 = t, rest = st.v < 2, lo = room[0], hi = room[1], span = P2(lo - 10, hi + 65); if hi - lo < TIGHT { return stroll(goals[goals.count - 1]) } // 地方太窄走不了弧线
        let brk = goals.first?.brake, near = !goals.isEmpty && brk == nil && st.x > span[1] - 160, R = o.R ?? (near ? 62 : lerp(64, 76, rnd())) * (rest || brk != nil ? 1 : 1.08); if rest { st.v = 0 }
        let wall = hi + 150, lead0 = cos(st.th + st.ka * 90); func turnAway(_ d: Double) { var g = Ask(); g.brake = 60; g.away = d; goals = [g] } // 根位置越过 wall 身体就会碰到箱壁：离得太近就顺势转开再停
        if let b = goals.first?.brake, lead0 > -0.2, st.x + b > wall - (rest ? 0 : 90) { turnAway(-1) }; if let b = goals.first?.brake, lead0 < 0.2, st.x - b < lo - 80 { turnAway(1) }
        let P = route(st, goals, R, span), X = P.X, TH = P.TH, KA = P.KA, n = X.count, S = Double(n - 1) * DS; func ci(_ i: Int) -> Int { min(n - 1, max(0, i)) }; func bend(_ i: Int) -> Double { clamp(abs(KA[ci(i)]) * P.RR[ci(i)]) }
        // 途中事件：放在直路上，彼此隔开
        struct Ev { var i: Int, kind: String, d: Double, a = 0.0, b = 0.0 }
        func calm(_ i: Int) -> Bool { for j in stride(from: -30, through: 30, by: 6) where bend(i + j) > 0.45 { return false }; return true }
        var ev: [Ev] = []; let how = o.pace.flatMap { WALKS[$0] }, want = o.events ?? how?.n ?? 1, gap = how?.gap ?? P2(95, 60), kinds = how?.kinds ?? (lastEv == "张望" ? ["嗅闻", "张望"] : ["张望", "嗅闻"])
        var i = 48 + Int(rnd() * 28); while i < n - 46 && Double(ev.count) < want { if calm(i) { let kd = kinds[ev.count % kinds.count], s = STOPS[kd]!; ev.append(Ev(i: i, kind: kd, d: lerp(s.0, s.1, rnd()))); lastEv = kd; i += Int(gap[0]) + Int(rnd() * gap[1]) }; i += 6 }
        // 速度：分段换步速，弯里收慢，嗅闻和停下之前用短步
        let cuts = [0] + ev.map { $0.i } + [n]; var base = [Double](repeating: 0, count: n), names = [String](repeating: "", count: n), last = lastPace
        for c in 1..<cuts.count { var m = o.pace ?? ""; if m.isEmpty { let s = ["行走", "快走", "慢走"].filter { $0 != last && ($0 != "慢走" || cuts[c] - cuts[c - 1] < 110) }; m = s[Int(rnd() * Double(s.count))] }; last = m
            let w = rnd() * 6, sn = (c - 1 < ev.count && ev[c - 1].kind == "嗅闻") || (c == cuts.count - 1 && o.end == "嗅闻"); for i in cuts[c - 1]..<max(cuts[c - 1], cuts[c]) { names[i] = m; base[i] = (sn && cuts[c] - i < 42 ? 115 : WALKS[m]!.v) * pace * (1 + 0.07 * sin(Double(i) / 22 + w)) } }
        lastPace = last
        var V = (0..<n).map { lerp(base[$0], min(250, 3.3 * P.RR[$0]), bend($0)) }; V[n - 1] = 0; for e in ev { V[e.i] = 0 } // 弯里约 2.7 弧度/秒，两头靠加减速收放
        if !rest { for i in 0..<min(n, 24) { V[i] = min(V[i], lerp(max(95, st.v * 0.8), 267, ease(Double(i - 4) / 20))) } } // 改道时先收一下步子
        func acc(_ i: Int) -> Double { lerp(ACC, TACC, bend(i)) }; V[0] = st.v; for i in 1..<n { V[i] = min(V[i], sqrt(V[i - 1] * V[i - 1] + 2 * acc(i) * DS)) }; if n > 2 { for i in stride(from: n - 2, to: 0, by: -1) { V[i] = min(V[i], sqrt(V[i + 1] * V[i + 1] + 2 * acc(i) * DS)) } }
        // 时间表
        let turnFirst = rest && TH.prefix(60).contains { abs($0 - st.th) > 0.6 }; var bt = [0.0], bs = [0.0], c0 = 0.0
        if rest { c0 = turnFirst ? 0.24 : 0.12; bt.append(c0); bs.append(0) }
        for i in 1..<n { c0 += 2 * DS / max(20, V[i] + V[i - 1]); bt.append(c0); bs.append(Double(i) * DS); if let j = ev.firstIndex(where: { $0.i == i }) { ev[j].a = c0; c0 += ev[j].d; ev[j].b = c0; bt.append(c0); bs.append(Double(i) * DS) } }
        let stop = c0; var bj = 0; func raw(_ q: Double) -> Double { if q <= 0 { return st.v * q }; if q >= stop { return S }; while bj > 0 && bt[bj] > q { bj -= 1 }; while bt[bj + 1] < q { bj += 1 }; return lerp(bs[bj], bs[bj + 1], (q - bt[bj]) / or(bt[bj + 1] - bt[bj], 1)) }
        let N = Int(ceil((stop + 1.9) / DT)), s = (0...N).map { i -> Double in var a = 0.0; for q in -5...5 { a += raw(Double(i) * DT + Double(q) * 0.02) }; return a / 11 }
        var yC = s.map { q -> Double in let a = samp(TH, (q + LEAD) / DS); return a + crab(a) }, yP = s.map { q -> Double in let b = samp(TH, (q - LEAD) / DS); return b + crab(b) }
        let turns = perform(&yC, &yP, rest); func rate(_ i: Int, _ y: [Double]) -> Double { abs(y[min(N, i + 5)] - y[max(0, i - 5)]) / (10 * DT) }
        let yr = (0...N).map { max(rate($0, yC), rate($0, yP)) }, sp = (0...N).map { clamp(yr[$0] / 2.6 + clamp(abs(st.ka) * 60) * exp(-Double($0) * DT / 0.5)) }
        var v: [Double] = [], ph: [Double] = [], bt4: [Double] = [], p4 = rest ? ceil(st.ph * 4 - 1e-6) / 4 - 1e-6 : st.ph, still = 9.0 // 弯里步频只略快，靠跨得更远来转。步频随速度变；停下后再走完一轮收脚
        for i in 0...N { v.append(i < N ? (s[i + 1] - s[i]) / DT : 0); let go = v[i] > 4; if go && still > 1.05 { p4 = ceil(p4 * 4 - 1e-6) / 4 - 1e-6 }; let T = max(0.62, 1.3 - 0.0015 * v[i]) * (how?.T ?? 1) * (1 - 0.2 * sp[i]); bt4.append(T); still = go ? 0 : still + DT / T; ph.append(p4); if still <= 1.05 { p4 += DT / T } }
        // 各通道，与当前姿态和速度平滑相接
        // 头不跟着弧线匀速转：胸要换边之前，眼先到、头在 0.34 秒内甩过去，等身体跟上
        struct Head { var a: Double, side: Double }; var heads: [Head] = [], side = cos(at(.yawH, t0)) > 0 ? 1.0 : -1.0; let side0 = side
        for i in 0...N { let g = cos(yC[i]) > 0 ? 1.0 : -1.0; if g == side { continue }; var j = i; while j > 0 && cos(yC[j]) * side < 0.945 { j -= 1 }; heads.append(Head(a: max(Double(j) * DT - 0.24, heads.last.map { $0.a + 0.5 } ?? 0.1), side: g)); side = g }
        func headAt(_ c: Double) -> P2 { var y = side0 > 0 ? 0 : PI, l = 0.0; for q in heads { let u = ease((c - q.a) / 0.34); y = lerp(y, q.side > 0 ? 0 : PI, u); l += q.side * 9 * u * (1 - ease((c - q.a - 0.7) / 0.5)) }; return P2(y, l) }
        let hd = (0...N).map { headAt(Double($0) * DT) }
        lane(.x, t0, s.map { samp(X, $0 / DS) }, 4); lane(.z, t0, s.map { samp(P.Z, $0 / DS) }, 4); lane(.yawC, t0, yC, rest ? 6 : 3.6); lane(.yawP, t0, yP, rest ? 5 : 3.4); lane(.yawH, t0, hd.map { $0[0] }, 10); lane(.look, t0, hd.map { $0[1] }, 10)
        func shown(_ c: Ch) -> [Double] { let e = k[c].ep; return e[e.count - 1].s[0].ys! }; let shC = shown(.yawC), shP = shown(.yawP)
        nav = Nav(t0: t0, t1: t0 + stop + 0.1, th: s.map { samp(TH, $0 / DS) }, ka: s.map { samp(KA, $0 / DS) }, v: v, ph: ph)

        // 落脚。直路：按侧序轮流，节拍来自步频。弯里：内侧前爪先打开领路，另一前爪撑住；之后哪只脚快够不着了才迈哪只，
        // 每步落在能撑得最久的位置。快停下时直接落在最终站位，停稳后只在差得明显时补一步。
        // 同一条路线用几组松紧各排一遍，挑最从容的一组。不用随机数，结果可复现
        var e = t0 + stop; func at60(_ c: Double) -> Int { min(N, max(0, Int(jsRound((c - t0) / DT)))) }; func far2(_ p: P2, _ q: P2) -> Double { Foundation.hypot(p[0] - q[0], p[1] - q[1]) }; func yaw(_ f: Foot, _ c: Double) -> Double { (f.front ? shC : shP)[at60(c)] }
        let HM = PerFoot { f in (0...N).map { home(f, t0 + Double($0) * DT) } }; func hm(_ f: Foot, _ c: Double) -> P2 { HM.a[f.rawValue][at60(c)] } // 各时刻的自然站位
        let halts = (ev.map { $0.a } + [stop]).map { t0 + $0 }; func inner(_ i: Int) -> Foot { samp(KA, (s[min(N, i + 12)] + LEAD) / DS) > 0 ? .RF : .LF }
        func apart(_ f: Foot, _ p: P2, _ q: P2, _ c: Double) -> Double { let y = yaw(f, c); return ((p[0] - q[0]) * sin(y) - (p[1] - q[1]) * cos(y)) * (f.left ? 1 : -1) } // p 在 q 外侧多远，负数就是两脚交叉
        struct Made { var f: Foot, a: Double, b: Double, q: P2, dist: Double, again = 0.0 }; struct Layout { var cost: Double, W: PerFoot<[Step]>, made: [Made] }
        func layout(_ HOLD: Double, _ LIMIT: Double, _ AHEAD: Double, _ swap: Bool, _ top: Double) -> Layout {
            var W = PerFoot { [lastStep($0).copy] }, made: [Made] = []
            func tail(_ g: Foot) -> Step { let l = W.a[g.rawValue]; return l[l.count - 1] }; func far(_ g: Foot, _ q: P2) -> Double { far2(tail(g).q, q) }; func lasts(_ g: Foot, _ c: Double) -> Double { var u = 0.0; while u < 0.8 && far(g, hm(g, c + u)) < LIMIT { u += 0.05 }; return u } // 现在的落脚点还能撑多久
            func soon(_ g: Foot, _ c: Double) -> Bool { far(g, hm(g, c)) >= LIMIT || far(g, hm(g, c + AHEAD / 2)) >= LIMIT || far(g, hm(g, c + AHEAD)) >= LIMIT }; func rush(_ g: Foot, _ c: Double) -> Double { lasts(g, c) - far(g, hm(g, c + 0.1)) / 1000 } // 越小越该先迈
            func spot(_ f: Foot, _ land: Double, _ i: Int) -> P2 { // 落点
                let now = hm(f, land), m = f.mate; var q: P2?
                if let h = halts.first(where: { $0 > land - 0.35 }), h - land < 1.1, case let en = hm(f, h + 0.15), far2(en, now) < 100 { q = en } // 停之前的最后一步
                else if sp[i] > 0.3 { var best = -1.0, k = 0.1; while k < 0.95 { let c = hm(f, land + k); if far2(c, now) > HOLD { break }; var u = 0.1; while u < 1.6 && far2(hm(f, land + u), c) < HOLD { u += 0.1 }; let z = u - far2(c, hm(f, land + u)) / 800; if z > best { best = z; q = c }; k += 0.1 } }
                if q == nil { q = hm(f, land + 0.335 * bt4[i]); var u = 0.4; while far(f, q!) < 80 && u < 0.8 { q = hm(f, land + u); u += 0.1 } } // 起步时身体还慢，先往前探够一步
                if far(m, hm(m, land + 0.1)) > LIMIT { return q! } // 另一只自己也马上要走，不用让它
                let y = yaw(f, land + 0.1), sg = f.left ? 1.0 : -1.0, w = 84 - apart(f, q!, tail(m).q, land + 0.1); return w > 0 ? P2(q![0] + sin(y) * sg * w, q![1] - cos(y) * sg * w) : q! } // 左右脚不踩到一起
            func plan(_ f: Foot, _ a: Double, _ i: Int) -> Made { let hurry = soon(f.mate, a + 0.1), d = hurry ? 0.2 : clamp(0.33 * bt4[i], 0.22, 0.42), q = spot(f, a + d, i), dist = far(f, q); return Made(f: f, a: a, b: a + max(d, min(hurry ? 0.22 : 0.3, dist / 1000)), q: q, dist: dist) }
            // 改主意时还在空中的脚：直接改落到新路线需要的地方，不先踩旧目标再重迈
            for f in FEET { let l = tail(f), rem = l.b - t0; if l.leap != nil || l.swing != nil || l.slide || rem < 0.1 { continue }; let q = spot(f, l.b, 1), k = min(1, 1300 * rem / or(far(f, q), 1)), fq = l.from.map { L2($0.q, l.q, ease((t0 - $0.t) / (l.b - $0.t))) } ?? l.q; l.from = (t0, fq); l.q = L2(fq, q, k) }
            var prev = Foot.LF, lead = turnFirst; for f in FEET where tail(f).a > tail(prev).a { prev = f }
            for i in 1...N { let c = t0 + Double(i) * DT, tick = floor(ph[i] * 4) > floor(ph[i - 1] * 4), idle = v[i] < 4 && v[min(N, i + 12)] < 4
                if !tick && !(i % 3 == 0 && FEET.contains { tail($0).b <= c && soon($0, c) }) { continue }
                let busy = FEET.map { tail($0).b }.sorted(by: >), a = max(c, busy[1] + 1e-4, tail(prev).a + 0.08), free = FEET.filter { tail($0).b <= a && tail($0.mate).b <= a }
                let by = free.map { ($0, rush($0, a)) }.enumerated().sorted { ($0.element.1, $0.offset) < ($1.element.1, $1.offset) }.map { $0.element.0 }, pickN = swap && made.isEmpty && by.count > 1 && lasts(by[1], a) < 0.3 ? 1 : 0; guard pickN < by.count else { continue }; let g = by[pickN]; var w: Made?
                if !tick { if a > c + 0.03 || !soon(g, a) { continue }; w = plan(g, a, i) } // 快够不着了（多半是突然改向），不等节拍
                else if lead { w = plan(inner(i), a, i) }
                else if sp[i] > 0.3 || lasts(g, a) < 0.2 { if lasts(g, a) < 0.42 { w = plan(g, a, i) } }
                else if idle { var h = free[0]; for y in free.dropFirst() where far(y, hm(y, a)) > far(h, hm(h, a)) { h = y }; let q = hm(h, a), dist = far(h, q); if dist > 70 { w = Made(f: h, a: a, b: a + 0.34, q: q, dist: dist) } }
                else { let at = ORDER.firstIndex(of: prev)!; for j in 1...4 where w == nil { let h = ORDER[(at + j) % 4]; if !free.contains(h) { continue }; let q = plan(h, a, i); if q.dist > 48 { w = q } } }
                guard var w, w.dist >= 48 else { continue }; let tl = tail(w.f), late = max(0, tl.b - w.a); w.a += late; w.b += late // 还悬着的脚先落地再迈
                lead = false; let lift = (v[i] < 105 ? 28.0 : 36) * clamp(0.55 + w.dist / 260, 0.6, 1.2) * (how?.lift ?? 1); w.again = w.a - tl.b; made.append(w); W[w.f].append(Step(a: w.a, b: w.b, p: tl.q, q: w.q, lift: lift, brisk: true)); prev = w.f; if Double(made.count) >= top { return Layout(cost: 1e9, W: W, made: made) } } // 步数已经超过目前最好的一组
            // 代价：步数，刚落地又抬，腿够不着，四脚钉住拧身，两脚交叉或贴在一起
            var cost = 0.0; for w in made { cost += 1 + (w.again < 0.2 ? 3 : 0) + (w.dist < 60 ? 1 : 0) }
            let keep = steps; steps = W; var i = 0
            while i <= N && cost < top { let c = t0 + Double(i) * DT, at = PerFoot { foot($0, c) }; for f in FEET { let q = at[f], h = hm(f, c), d = Foundation.hypot(q.x - h[0], q.z - h[1]), d1 = max(0, d - 160), d2 = max(0, d - 185); cost += d1 * d1 / 200 + d2 * d2 / 15 }
                if i > 15 && sp[i] > 0.5 && FEET.allSatisfy({ at[$0].lock }) { cost += 0.5 } // 身体在转，四脚却都钉着
                for (lf, rf) in [(Foot.LF, Foot.RF), (.LH, .RH)] { let l = at[lf], r = at[rf], x = apart(lf, P2(l.x, l.z), P2(r.x, r.z), c); cost += 0.4 * clamp(-x / 60) + ((l.h - r.h).isNaN ? .nan : 0.8 * clamp((75 - hypot(l.x - r.x, l.z - r.z, l.h - r.h)) / 40)) }; i += 3 }
            steps = keep; return Layout(cost: cost, W: W, made: made) }
        var best: Layout?; let bent = sp[0] > 0.3 || stride(from: 0, through: N, by: 6).contains { sp[$0] > 0.3 }
        for L in bent ? [148.0, 130, 112, 165] : [148] { for H in bent ? [112.0, 95, 128] : [112] { for A in bent ? [0.1, 0.2] : [0.1] { let r = layout(H, L, A, false, best?.cost ?? 1e9); if best == nil || r.cost < best!.cost { best = r }; if !rest && bent { let z = layout(H, L, A, true, best!.cost); if z.cost < best!.cost { best = z } } } } } // 改向时再试试先迈另一只
        for f in FEET { steps[f].removeLast(); steps[f] += best!.W[f] }; for w in best!.made { e = max(e, w.b) }
        phase = ph[N]; for w in turns where w.d > 1.8 { lock(t0 + w.h + 0.42 * (w.e - w.h), t0 + w.h + 0.56 * (w.e - w.h), "hip-drive") } // 后腿正把胯蹬过来，最多约 0.2 秒
        // 重心：只在转身时加。胸、胯各自移向正在承重的脚；落地的一下沉，蹬起的一下抬
        do { func blur(_ a0: [Double], _ r: Int) -> [Double] { var a = a0; for _ in 0..<2 { var o = [0.0]; o.reserveCapacity(a.count + 1); for x in a { o.append(o[o.count - 1] + x) }; let m = a.count - 1; a = (0...m).map { i in let p = max(0, i - r), q = min(m, i + r); return (o[q + 1] - o[p]) / Double(q - p + 1) } }; return a }
            let act = yr.map { clamp($0 / 1.6) }, on = blur((0...N).map { i in act[max(0, i - 8)..<min(N + 1, i + 36)].max()! }, 7), bob = how?.bob ?? 0 // 提前 0.6 秒启用：先移重心，再抬脚
            for (F, cx, cz, cd, l, r) in [(true, Ch.wCx, Ch.wCz, Ch.dC, Foot.LF, Foot.RF), (false, .wPx, .wPz, .dP, .LH, .RH)] { var Wx: [Double] = [], Wz: [Double] = [], Wd: [Double] = []
                for i in 0...N { let c = t0 + Double(i) * DT, hl = hm(l, c), hr = hm(r, c), mx = (hl[0] + hr[0]) / 2, mz = (hl[1] + hr[1]) / 2; var sx = 0.0, sz = 0.0, sw = 0.12, dip = 0.0
                    for f in [l, r] { let w = load(steps[f], c), q = foot(f, c); sx += w * (q.x - mx); sz += w * (q.z - mz); sw += w; for g in steps[f] where g.b > t0 - 0.4 { dip -= (F ? 17 : 15) * bump2((c - g.b + 0.03) / 0.34); dip += (F ? 7 : 11) * bump2((c - g.a + 0.16) / 0.3) } }
                    let gx = 0.8 * sx / sw, gz = 0.8 * sz / sw, m = or(Foundation.hypot(gx, gz), 1), lim = 75 * tanh(m / 75) / m; Wx.append(on[i] * gx * lim); Wz.append(on[i] * gz * lim); Wd.append(on[i] * dip + bob * clamp(v[i] / 90) * cos(4 * PI * (ph[i] - (F ? 0.415 : 0.29)))) } // bob：悬脚摆到一半时身子最高，胯比胸早一点
                for (c, a, w) in [(cx, Wx, 8), (cz, Wz, 8), (cd, Wd, 3)] { var y = blur(a, w); let q = k[c], v0 = q.at(t0), r0 = q.rate(t0, 1e-3); q.hold(t0); let off = v0 - y[0], r = r0 - (y[1] - y[0]) / DT; for i in 0...N { let u = Double(i) * DT; y[i] += (off + (r + 9 * off) * u) * exp(-9 * u) }; y[N] = 0; for i in 0..<20 where N - i >= 0 { y[N - i] *= Double(i) / 20 }; q.curve(t0, t0 + Double(N) * DT, y, DT) } } }
        // 头、尾、耳、眨眼
        func walkHead(_ a: Double, _ m: Bool) { k.headU.to(a, a + 0.55, 100 - (m ? 6 : 0)); k.headF.to(a, a + 0.55, 86); k.tail.to(a, a + 0.9, m ? 0.96 : lerp(0.95, 1.2, rnd())) }
        walkHead(t0, V[min(n - 1, 45)] < 110)
        for q in ev { act(q.kind, t0 + q.a - 0.12, q.d + 0.1); walkHead(t0 + q.b - 0.15, V[min(n - 1, q.i + 45)] < 110) }
        if let x = o.end { e = max(e, act(x, t0 + stop - 0.1, x == "张望" ? 2.4 : 2.1)) }
        k.headU.to(e - 0.3, e + 0.3, 112); k.headF.to(e - 0.3, e + 0.3, 78)
        let fin = cos(TH[n - 1]) > 0 ? 1.0 : -1.0; func free(_ q: Double) -> Bool { !ev.contains { q > $0.a - 0.9 && q < $0.b + 0.2 } && !heads.contains { q > $0.a - 1.1 && q < $0.a + 1.5 } }
        for q in heads { let u = t0 + q.a, b = k.hC.end; headTurn(u, q.side, false); let w = turns.first { t0 + $0.b > u && $0.a + t0 < u + 1 } ?? Turn(a: u - t0 + 0.15, b: u - t0 + 0.9, h: .nan, e: u - t0 + 1.1, g: 0, d: 1.5), c1 = t0 + w.a + 0.42 * (w.b - w.a), big = clamp(w.d / 2.6), bP = k.hP.end
            // 头：先转到够得着的角度，等胸换到领路前爪上再转第二下，一直领先身体；胯甩过来时才放松回平时的脸
            let h2 = max(u + 0.24, c1 - 0.1); k.hy.to(u, u + 0.26, q.side * 0.46).to(h2, h2 + 0.3, q.side * lerp(0.55, 0.8, big)).to(t0 + w.b - 0.12, max(t0 + w.e, t0 + w.b + 0.4), 0)
            k.nod.to(c1 - 0.1, c1 + 0.08, 0.6).to(c1 + 0.08, c1 + 0.34, 0); k.ex.to(u + 0.5, u + 0.7, q.side * 6).to(t0 + w.b, t0 + w.b + 0.3, 0)
            let d1 = max(u + 0.22, t0 + w.a + 0.1), d2 = max(d1, t0 + w.b - 0.1), p0 = w.h.isNaN ? .nan : max(u, t0 + w.h - 0.05), p1 = max(p0 + 0.25, t0 + w.a + 0.55), p2 = max(p1, t0 + w.b); k.hC.to(u, d1, b - 14).to(d2, d2 + 0.5, b); k.hP.to(p0, p1, bP - 16).to(p2, p2 + 0.5, bP); k.tail.to(u, u + 0.3, 1).to(t0 + w.e - 0.2, t0 + w.e + 0.5, 1.08) } // 压低重心换脚，尾巴放低，最后收势
        if !heads.contains(where: { $0.a < 0.8 }) { k.ex.to(t0 + 0.02, t0 + 0.1, fin * 9).to(t0 + 0.5, t0 + 0.65, 0) } // 起步先看目标
        var q = 1 + rnd(); while q < stop { if free(q) { blinkAt(t0 + q); let r = rnd(); if r < 0.6 { twitch(t0 + q + 0.8, floor(rnd() * 3), 0.7) }; if r > 0.3 && q + 1 < stop { glance(t0 + q + 0.1, r < 0.65 ? fin * 9 : lerp(-5, 5, rnd()), r < 0.65 ? 0 : 6, 0.45 + r * 0.4) } }; q += 2.2 + rnd() * 2 } // 眨眼后换个看的地方：前方或脚下
        // 动作名由实际轨迹得出
        var wide = [Bool](repeating: false, count: n), wi = 0; while wi < n { if bend(wi) > 0.25 { var j = wi; while j < n - 1 && bend(j) > 0.25 { j += 1 }; if abs(TH[j] - TH[wi]) > 0.7 { for x in wi..<j { wide[x] = true } }; wi = j }; wi += 1 }
        var seen: [(String, Double, Double)] = [], ii = 0; while ii <= N && Double(ii) * DT < stop { let c = Double(ii) * DT, g = ev.first { c >= $0.a && c < $0.b }, qi = ci(Int(floor(s[ii] / DS))), nm = g != nil ? STOPS[g!.kind]!.2 : wide[qi] || (turnFirst && c < 0.4) ? "转身" : o.name ?? names[qi]; if let l = seen.last, l.0 == nm { seen[seen.count - 1].2 = c } else { seen.append((nm, c, c)) }; ii += 1 }
        var kept: [(String, Double, Double)] = []; for q in seen { if let l = kept.last, q.2 - q.1 < 0.35 || q.0 == l.0 { kept[kept.count - 1].2 = q.2 } else { kept.append(q) } }
        for (i, q) in kept.enumerated() { self.st(q.0, t0 + q.1, i + 1 < kept.count ? t0 + kept[i + 1].1 : o.end != nil ? t0 + stop : e, nil, true) }; if let x = o.end { self.st(x == "张望" ? "张望" : "嗅闻", t0 + stop, e, nil, true) }
        if let how, e - t0 > 0.6 { for (c, x) in how.pose { lay(c, t0, [[min(0.6, (e - t0) * 0.35), x], [e - t0 - 0.35, x], [e - t0, 0]]) } }; dir = fin; t = e + 0.1; return self }

    /// 停着做的小动作。只用头、眼、耳和前身重心，四只脚不动。返回做完的时刻
    @discardableResult func act(_ kind: String, _ a: Double, _ d: Double) -> Double {
        let k = tr, b = a + d, y1 = k.yawC.end, y0 = k.yawC.at(a), q = (cos(abs(y0 - y1) < 0.3 ? y1 : y0)) > 0 ? 1.0 : -1.0
        switch kind {
        case "张望": let m = a + d * 0.52; k.ex.to(a, a + 0.07, -q * 11).to(a + 0.4, a + 0.6, -q * 4).to(m - 0.1, m - 0.03, q * 11).to(m + 0.35, m + 0.55, q * 3).to(b - 0.3, b - 0.2, 0); k.ey.to(a, a + 0.07, -4).to(m - 0.1, m - 0.03, 1).to(b - 0.3, b - 0.2, 0) // 眼先到，脸随后
            k.gx.to(a + 0.1, a + 0.4, -q * 9).to(m, m + 0.3, q * 11).to(b - 0.3, b, 0); k.nod.to(a + 0.1, a + 0.25, 0.7).to(a + 0.25, a + 0.5, 0).to(m, m + 0.14, 0.8).to(m + 0.14, m + 0.36, 0)
            k.gz.to(a + 0.1, a + 0.42, q * 1.6).to(m, m + 0.32, q * 0.2).to(b - 0.35, b + 0.1, 0); k.headU.to(a, a + 0.5, 121); k.headF.to(a, a + 0.5, 74); k.tilt.to(a + 0.2, a + 0.7, 0.3).to(m, m + 0.5, 0); k.tail.to(a, a + 0.7, 1.35); twitch(a + 0.1, q > 0 ? 0 : 1, 0.8); twitch(m, 2, 0.5); blinkAt(m - 0.05)
        case "回头": see(a - 0.14, d + 0.02, 0.6); k.headU.to(a - 0.1, a + 0.25, 146).to(b - 0.15, b + 0.25, 146); k.tilt.to(a, a + 0.3, (rnd() - 0.5) * 0.9).to(b - 0.1, b + 0.2, 0); twitch(a + 0.12, 2, -0.3); k.pup.to(a, a + 0.3, 0.7).to(b, b + 0.3, 0) // 脚一停头就甩过来盯着你，尾巴还竖着
        case "顿": k.headF.to(a, a + 0.25, 104).to(b - 0.15, b + 0.25, 86); k.ex.to(a, a + 0.07, q * 11).to(b, b + 0.15, 0); k.nod.to(a + 0.05, a + 0.22, -0.5).to(b - 0.1, b + 0.1, 0); k.tilt.to(a + 0.1, a + 0.4, (rnd() - 0.5) * 0.7).to(b, b + 0.3, 0); twitch(a + 0.1, floor(rnd() * 3), 0.8) // 探着头停一下，耳朵一转，眼睛往前够
        default: k.headU.to(a, a + 0.7, -28).to(b - 0.65, b + 0.1, 112); k.headF.to(a, a + 0.7, 122).to(b - 0.65, b + 0.1, 78); k.hC.to(a, a + 0.7, 214).to(b - 0.65, b + 0.1, 256); k.tilt.to(a + 0.1, a + 0.6, -0.45).to(b - 0.5, b, 0)
            glance(a, q * 3, 10, d - 0.55); k.snf.to(a + 0.5, a + 0.7, 1).to(b - 0.6, b - 0.45, 0); k.tail.to(a, a + 0.6, 0.8); twitch(a + 0.7, 1, 0.6); twitch(a + 1.1, 0, 0.5); blinkAt(b - 0.5) }
        return b + 0.1 }
    @discardableResult func pause(_ kind: String) -> Plan { let a = t, e = act(kind, a, kind == "张望" ? 2.6 : 2.1); st(kind, a, e, nil, true); t = e; return self }
    /// 趴着张望：抬头、看两边，不起身
    @discardableResult func peek() -> Plan {
        let a = t, k = tr, m = dir; k.blink.to(a, a + 0.4, 0); k.h.to(a, a + 0.7, 0.5); k.look.to(a + 0.5, a + 0.8, -m * 16).to(a + 1.3, a + 1.6, m * 16).to(a + 2.2, a + 2.6, 0); k.ex.to(a + 0.4, a + 0.48, -m * 10).to(a + 0.8, a + 1, 0).to(a + 1.2, a + 1.28, m * 10).to(a + 1.6, a + 1.8, 0); k.nod.to(a + 1.3, a + 1.45, 0.7).to(a + 1.45, a + 1.65, 0)
        twitch(a + 0.5, 2, 0.7); k.blink.to(a + 2.5, a + 3, 0.3); k.h.to(a + 2.5, a + 3.2, 0.5); st("趴着张望", a, a + 3.2); t = a + 3.2; return self }
    /// 走到 x 并朝着 s：来的方向不对就先走过头一点，再弯回来
    @discardableResult func arrive(_ x: Double, _ z: Double, _ s: Double, _ o: Ask = Ask()) -> Plan {
        let u = (tr.x.end - x) * s, near = u > -60 && !(dir * s > 0 && u < 40), v = x - s * 230; var g = Ask(); g.x = x; g.z = z
        if near && clamp(v, room[0], room[1]) != v { if abs(u) > 60 { var q = o; q.end = nil; travel([g], q) }; var h = Ask(); h.x = x; h.face = s; return stroll(h) } // 弯回来要的地方在墙外：直着走到，再原地转
        g.face = s; g.exact = true; var h = Ask(); h.x = v; h.z = -70; h.via = true; return travel(near ? [h, g] : [g], o) }

    // ---------- 接新动作 ----------
    /// 最早能改主意的时刻。没有锁定就是现在；锁定中取过渡点，在它之后的一小段里挑接过去最省力的一刻，等待也算代价。low：接下来要趴着
    func safeTime(_ t: Double, _ low: Bool = false) -> Double {
        guard let l = lockAt(t) else { return t }; if l.slack == 0 { return l.b }; var best = l.b, m = 1e9, u = l.b
        while u <= l.b + l.slack + 1e-9 { let c = 9 * (u - l.b) + blendCost(at(.hC, u) - (low ? 212 : 256), tr.hC.rate(u, 1e-3), 0.16) + blendCost(at(.hP, u) - (low ? 206 : 262), tr.hP.rate(u, 1e-3), 0.18); if c < m { m = c; best = u }; u += 0.02 }; return best }
    /// 从 T 起清空后面的计划，保留当前姿态、速度和正在落下的脚。返回当时是不是在走
    @discardableResult func cutAt(_ T: Double, _ hold: Bool = false) -> Bool {
        let st = navAt(T), moving = st.v >= 2, k = tr; for f in FEET { for q in steps[f] where q.swing != nil && q.a <= T && q.b > T && q.swing!.B == nil { q.swing!.B = P2(at(.x, q.b), at(.z, q.b)) } } // 悬着的脚按原来的落点算，后面的路线清掉也不跳
        for n in k.keys where !CARRIED.contains(n) { if moving && NAV.contains(n) { k[n].hold(T) } else if n == .yawC || n == .yawP { k[n].coast(T, BLEND[n]![0]) } else { cutBlend(n, T) } }
        do { let n = jsRound((at(.yawC, T) - PI / 2) / (2 * PI)); for c in [Ch.yawC, .yawP] { k[c].unwind(n) } } // 背着身转到一半被打断：按最近的那边接着转
        if !moving { run = nil; laps = nil; phase = st.ph; if let n = nav, T < n.t1 { nav = nil } } // 刚起步就被打断：剩下的路线作废
        laps = laps?.filter { $0.t0 <= T }; for f in FEET { steps[f] = steps[f].filter { $0.a <= T } }
        states = states.filter { $0.a <= T }; if let l = states.last { states[states.count - 1].b = min(l.b, T) }
        jumps = jumps.filter { $0.a <= T }; if !jumps.contains(where: { $0.b > T }) { for f in FEET { let q = lastStep(f); if q.leap != nil && q.b > T { setDown(f, T) } } } // 脚已经抬了、人还没跳就改主意：就近放下
        earTw = earTw.filter { $0.t < T + 0.3 }; refs = refs.filter { $0.t <= T }; locks = locks.filter { $0.a < T }; bites = bites.filter { $0.t <= T }
        let w = at(.w, T); falling = k.w.rate(T) > 0.02; down = w > 0.05; awake = !down; asleep = asleepAt(T); dir = down ? -refs[refs.count - 1].m : dir2(T); places = places.filter { $0.t <= T }; deck = places[places.count - 1].deck; nook = places[places.count - 1].nook; t = T; since = T // 趴到几成都从几成接起
        for n in [Ch.hy, .wCx, .wCz, .wPx, .wPz, .dC, .dP] { k[n].to(T, T + 0.35, 0) }; k.gz.to(T, T + 0.4, 0); k.gx.to(T, T + 0.3, 0); k.snf.to(T, T + 0.2, 0); k.ex.to(T + 0.3, T + 0.45, 0); k.ey.to(T, T + 0.15, 0); k.nod.to(T, T + 0.2, 0)
        looks = looks.filter { $0.a <= T }; for q in looks where q.e < 1e8 { q.e = min(q.e, max(T, q.a + 0.45)) } // 正在看人就先移开眼；“注意”通道自己管的那一次不动
        for n in REP_ZERO { let z = hold && goal != nil ? goal[n] : 0; if abs(k[n].end - z) > 1e-6 { k[n].to(T, T + (n == .flop ? 0.35 + 0.75 * min(1, abs(k[n].at(T))) : n == .tailF ? 0.6 : n == .n0 || n == .f0 || n == .k0 ? 0.34 : 0.3), z) } } // 接手时揣着的手、侧躺的身子照样，不先回正再过去
        if hold { return moving }
        if !down { k.headU.to(T, T + 0.5, 112); k.headF.to(T, T + 0.5, 78); k.hC.to(T, T + 0.5, 256); k.hP.to(T, T + 0.5, 262); k.arch.to(T, T + 0.5, 0); k.tilt.to(T, T + 0.4, 0); k.blink.to(T, T + 0.2, 0); k.wig.to(T, T + 0.1, 0); k.push.to(T, T + 0.3, 0); k.w.to(T, T + 0.3, 0); k.tail.to(T, T + 0.6, 1); k.h.to(T, T + 0.4, 0.95); if !moving { k.yawH.to(T, T + 0.3, dir > 0 ? 0 : PI) } }
        return moving }
    /// 收到意图后马上有的反应：只动耳朵和眼睛
    func notice(_ t: Double, _ x: Double? = nil) { if noticed > t - 0.25 && noticed <= t { return }; noticed = t; twitch(t + 0.1, 2, 0.6, t); if let x, at(.blink, t) < 0.5 { tr.ex.to(t + 0.02, t + 0.09, 11 * sign(x - at(.x, t))).to(t + 0.6, t + 0.75, 0) } }
    func asleepAt(_ t: Double) -> Bool { max(at(.w, t), at(.lay, t)) > 0.5 && at(.blink, t) > 0.6 && (goal == nil || POSE[goal.pose][.blink] > 0.9 || goal.pose == "flat") }
    /// 听见但不理：只转一只耳朵；或只瞥一眼
    @discardableResult func ignore(_ t: Double, _ kind: LookKind = .ear, _ d: Double = 1) -> Plan { looks.append(Look(kind, a: t, e: t + d, j: rnd() < 0.5 ? 0 : 1)); return self }
    /// 呼唤。先记次数（6 秒内算连续），再决定怎么回应；不改脚和躯干，也不叫醒它。
    /// 醒着：真的看人 / 只瞥一眼 / 只转耳朵，被晾之后再叫一定会看。睡着：第一次动一只耳，第二次两只耳，第三次才半睁眼看人。
    /// 进行中的再次呼唤并入同一次回应：同级延长（最长 4 秒），更高一级接在后面，幅度不相加
    @discardableResult func call(_ t: Double, _ style: String? = nil) -> Call {
        calls = calls.filter { $0.ask <= t }; heard = heard.filter { $0 <= t && $0 > t - 6 }; heard.append(t)
        let n = heard.count, l = calls.last, on = l.flatMap { t < $0.e ? $0 : nil }, zz = asleepAt(t); var kind = LookKind.ear
        if zz { kind = n >= 3 || on?.kind == .drowsy ? .drowsy : n == 2 ? .stir : .snooze } // 睡着时不接受指定，免得被强迫睁眼
        else if let s = style, let q = ["look": LookKind.look, "glance": .glance, "ear": .ear][s] { kind = q }
        else { let r = rnd(), fed = l != nil && l!.kind == .look && on == nil && t < l!.e + 3; kind = (l != nil && l!.kind != .look && t < l!.e + 4) || (l == nil && !truthy(style)) || on?.kind == .look ? .look : r < (fed ? 0.3 : 0.6) ? .look : r < 0.8 ? .glance : .ear }
        func rank(_ k: LookKind) -> Int { switch k { case .ear, .snooze: return 0; case .glance, .stir: return 1; default: return 2 } }; func long(_ k: LookKind) -> Double { switch k { case .ear: return 1.1; case .glance: return 0.6; case .look: return 1.6; case .snooze: return 0.8; case .stir: return 0.9; case .drowsy: return 1.9 } }; func s(_ k: LookKind) -> Bool { k == .snooze || k == .stir }
        if let on { let q = on.parts[on.parts.count - 1]; on.merged += 1
            if rank(kind) > rank(q.kind) || (s(kind) != s(q.kind) && kind != q.kind) { let a = max(t, on.a); on.parts.append(Look(kind, a: a, e: a + long(kind))); on.kind = kind } else if kind == .look || kind == .drowsy { q.e = max(q.e, min(q.a + (kind == .look ? 4 : 3), t + 1.3)) }
            on.e = on.parts.map { $0.e }.max()!; if on.kind == .drowsy { heard = Array(heard.suffix(2)) }; return on }
        if !zz { twitch(t + 0.08, dir > 0 ? 0 : 1, 0.5, t) } // 任何状态下先有耳朵的反应
        let u = kind == .look ? lockAt(t)?.b ?? t : t, c = Call(ask: t, a: t, e: u + long(kind), kind: kind, parts: [Look(kind, a: u, e: u + long(kind))]); if u > t { c.parts.insert(Look(.glance, a: t, e: u + 0.1), at: 0) } // 锁定中只用眼睛和耳朵，头等过渡点再转
        calls.append(c); return c }
    /// 丢掉 t 以前的历史，长时间运行不增长
    func compact(_ t: Double) {
        laps = laps?.filter { $0.t1 + 1 > t }; for q in tr.all { q.fold(t) }; for f in FEET { while steps[f].count > 1 && steps[f][1].a <= t { steps[f].removeFirst() } }
        let l = states.last; states = states.filter { $0.b > t }; if states.isEmpty, let l { states = [l] } else if let l, l.b <= t { states.append(l) }
        locks = locks.filter { $0.b > t }; voice = voice.filter { $0.b + 1 > t }; bites = bites.filter { $0.t + 1 > t }; jumps = jumps.filter { $0.b + 1 > t }; earTw = earTw.filter { $0.t > t - 1 }; calls = calls.filter { $0.e + 5 > t }; looks = looks.filter { $0.e + 2 > t }
        while places.count > 1 && places[1].t <= t { places.removeFirst() }; while refs.count > 1 && refs[1].t <= t { refs.removeFirst() } }
}
/// 切断时照旧的那几条：在意什么、心情怎样不归动作管
private let CARRIED: Set<Ch> = [.aYou, .aX, .aY, .aH, .aE, .mTail, .mLid, .mEar, .mHead, .mStop]
