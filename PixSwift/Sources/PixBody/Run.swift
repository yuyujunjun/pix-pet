// 跑：小跑、低平小跑、狂奔。几种步态是同一段代码、几行数据（GAITS），执行里没有步态名。走路归 Motion
// 相位 φ 每走一个周期加 1。feet：每只脚的落地相位、支撑占周期的比例、落点偏前多少（近前 NF、远前 FF、近后 NH、远后 FH）
// 身体的起伏 wave 是相对站姿的增量，按相位循环。脚踩住时钉在世界坐标上，腾空时相对身体画弧
// 一次跑 = 蓄势 prep → 加速 ramp → 匀速 → 刹住 brake。任何时刻被打断都从当时的速度直接刹住（halt）
import Foundation
private let DT = 1.0 / 60, YAW = 0.2
/// 前腿、后腿各一份
struct FH<T> { var F: T, H: T; subscript(_ f: Foot) -> T { f.front ? F : H } }
struct Gait {
    var label: String, v: Double, T: Double, down: String, min: Double, phi0: Double, end: Double, every: Double, first: Double, prep: Double, ramp: Double, brake: Double, soft: Bool, rise: Double, back: Double
    var k: FH<P2>, lift: FH<Double>, crest: FH<Double>, feet: [String: [Double]], wave: [Ch: [[Double]]], base: [Ch: Double], crouch: [Ch: Double], sink: [Ch: Double], slide: P2, wheel: Double
    var chs: [Ch] { var r: [Ch] = []; for c in Array(wave.keys) + Array(base.keys) + Array(crouch.keys) + Array(sink.keys) where !r.contains(c) { r.append(c) }; return r } }
/// down：要改成走时先换到哪种步态再收。every：隔多少个周期可以收一次步。crest：悬着的脚什么时候抬得最高，小于 1 偏早，大于 1 偏晚。first：第一步前后甩的上限
let GAITS: [String: Gait] = [
    // 小跑：对角两脚同起同落，一个周期两次腾空
    "trot": Gait(label: "小跑", v: 400, T: 0.56, down: "trot", min: 120, phi0: 0.2, end: 0.5, every: 0.5, first: 1.5, prep: 0.12, ramp: 0.34, brake: 0.5, soft: true, rise: 0.12, back: 10, k: FH(F: P2(5, 4.2), H: P2(6.8, 4.6)), lift: FH(F: 132, H: 74), crest: FH(F: 0.85, H: 1.05),
        feet: ["NH": [0, 0.33, -22], "FF": [0, 0.33, 56], "FH": [0.5, 0.33, -22], "NF": [0.5, 0.33, 56]],
        wave: [.hC: [[0.16, -24], [0.42, 60], [0.66, -24], [0.92, 60]], .hP: [[0.18, -30], [0.44, 56], [0.68, -30], [0.94, 56]], .headU: [[0.19, 12], [0.46, -16], [0.69, 12], [0.96, -16]], .arch: [[0.17, -8], [0.44, 8], [0.67, -8], [0.94, 8]], .tail: [[0, -0.06], [0.25, 0.05], [0.5, -0.06], [0.75, 0.05]]],
        base: [.headF: 6, .headU: 26, .tail: -0.24, .flatA: -0.15, .flatB: -0.15], crouch: [.hC: -14, .hP: -20], sink: [.hP: -16, .hC: -8], slide: P2(0, 0), wheel: 1),
    // 低平小跑：猫平常赶路的样子。总有两脚踩着，没有腾空；背几乎不动，爪子贴地掠过，头压低与背平
    "jog": Gait(label: "低平小跑", v: 400, T: 0.6, down: "jog", min: 120, phi0: 0.2, end: 0.5, every: 0.5, first: 1.5, prep: 0.1, ramp: 0.34, brake: 0.5, soft: true, rise: 0.12, back: 6, k: FH(F: P2(2.2, 1.5), H: P2(2.2, 1.5)), lift: FH(F: 46, H: 34), crest: FH(F: 0.95, H: 1),
        feet: ["NH": [0, 0.52, -8], "FF": [0, 0.52, 30], "FH": [0.5, 0.52, -8], "NF": [0.5, 0.52, 30]],
        wave: [.hC: [[0.12, -5], [0.37, 5], [0.62, -5], [0.87, 5]], .hP: [[0.15, -4], [0.4, 4], [0.65, -4], [0.9, 4]], .arch: [[0.12, -3], [0.37, 3], [0.62, -3], [0.87, 3]], .tail: [[0, -0.03], [0.25, 0.03], [0.5, -0.03], [0.75, 0.03]]],
        base: [.hC: -20, .hP: -14, .headF: 28, .headU: -74, .tail: -0.5, .flatA: 0.1, .flatB: 0.1], crouch: [.hC: -10, .hP: -14], sink: [.hP: -14, .hC: -6], slide: P2(0, 0), wheel: 1),
    // 狂奔：像猎豹。两后脚一起蹬 → 伸展腾空 → 两前脚一起落 → 弓背收拢腾空，后脚伸到前脚印前面。躯干定长，伸缩全在腿和脊背
    "zoom": Gait(label: "狂奔", v: 1050, T: 0.5, down: "jog", min: 260, phi0: 0.04, end: 0.5, every: 1, first: 2.5, prep: 0.26, ramp: 0.3, brake: 0.5, soft: false, rise: 0.3, back: 34, k: FH(F: P2(1.1, 0.9), H: P2(3.2, 1.3)), lift: FH(F: 168, H: 116), crest: FH(F: 1.75, H: 0.62),
        feet: ["FH": [0, 0.34, 4], "NH": [0.03, 0.34, 18], "NF": [0.56, 0.25, 74], "FF": [0.595, 0.25, 92]],
        wave: [.hC: [[0.05, -8], [0.2, 26], [0.47, 74], [0.68, -40], [0.89, 34]], .hP: [[0.1, -44], [0.24, -8], [0.47, 62], [0.68, 44], [0.89, 40]], .cmp: [[0, 10], [0.2, 1], [0.44, -4], [0.62, 0], [0.89, 12]], .arch: [[0, 60], [0.2, 0], [0.46, -30], [0.66, 12], [0.9, 92]], .headU: [[0.06, -34], [0.24, -46], [0.46, -62], [0.68, -16], [0.89, -40]], .headF: [[0, 26], [0.22, 34], [0.46, 42], [0.7, 28], [0.9, 20]], .tail: [[0, -0.38], [0.25, -0.48], [0.5, -0.44], [0.75, -0.34]]],
        base: [.flatA: 0.8, .flatB: 0.8, .pup: 0.9], crouch: [.hC: -52, .hP: -74, .headU: -34, .headF: 16, .arch: 16, .tail: -0.55, .rump: 1.2], sink: [.hP: -88, .hC: 2, .headU: 8, .headF: -14, .arch: 14, .tail: 0.35, .cmp: 20], slide: P2(84, 42), wheel: 0.8)]
/// 走着猛地站住，按这个收
private let STEP = Gait(label: "", v: 400, T: 1, down: "", min: 0, phi0: 0, end: 0, every: 1, first: 0, prep: 0, ramp: 0, brake: 0.5, soft: true, rise: 0, back: 0, k: FH(F: P2(0, 0), H: P2(0, 0)), lift: FH(F: 0, H: 0), crest: FH(F: 1, H: 1), feet: [:], wave: [:], base: [:], crouch: [:], sink: [.hP: -14], slide: P2(0, 0), wheel: 1)
private let REACHED = 165.0 // 脚离它该在的地方超过这么远就要补一步；正常走路到不了
struct Lap { var g: String, t0: Double, tA: Double, t1: Double, T: Double, phi0: Double, d: Double }

private func cyc(_ L: [[Double]], _ u0: Double) -> Double { let u = u0 - floor(u0), n = L.count; var i = 0; while i < n && L[i][0] <= u { i += 1 }; let a = L[(i + n - 1) % n], b = L[i % n], A = a[0] - (i > 0 ? 0 : 1), B = b[0] + (i < n ? 0 : 1), q = (u - A) / or(B - A, 1); return lerp(a[1], b[1], (1 - cos(PI * q)) / 2) }
private func isNear(_ f: Foot, _ d: Double) -> Bool { f.left == (d < 0) }
private func slot(_ f: Foot, _ d: Double) -> String { (isNear(f, d) ? "N" : "F") + (f.front ? "F" : "H") }
private func smooth(_ x: Double) -> Double { let u = clamp(x); return u * u * (3 - 2 * u) }
private func area(_ x: Double) -> Double { let u = clamp(x); return u * u * u - u * u * u * u / 2 } // smooth 的积分
private func glide(_ x: Double, _ soft: Bool) -> Double { let u = clamp(x); return soft ? u - area(u) : (1 - pow(1 - u, 2.5)) / 2.5 } // 刹住时走过的路，按 初速 × 时长 计
/// 腾空的脚：相对身体的位置用三次曲线，两端速度给定
private func herm(_ a: P2, _ b: P2, _ m0: P2, _ m1: P2, _ u: Double) -> P2 { let u2 = u * u, u3 = u2 * u; let h0 = 2 * u3 - 3 * u2 + 1, h1 = u3 - 2 * u2 + u, h2 = 3 * u2 - 2 * u3, h3 = u3 - u2; return a * h0 + m0 * h1 + b * h2 + m1 * h3 }

extension Plan {
    func swingAt(_ s: Step, _ t: Double) -> FootAt {
        let D = s.b - s.a, u = clamp((t - s.a) / D), w = s.swing!; func c(_ q: Double) -> P2 { P2(at(.x, q), at(.z, q)) }
        let r = c(t) + herm(s.p - c(s.a), s.q - (w.B ?? c(s.b)), w.m0 * D, w.m1 * D, u)
        let fall = w.h0 * (1 - u) * (1 - u) * (1 + 2 * u), hump = w.H * pow(sin(PI * pow(u, w.e)), 1.15) * smooth((t - s.a) / 0.05) // 离地头三帧带起来，不一帧窜到半高
        return FootAt(x: r[0], z: r[1], h: hump.isNaN ? 0 : max(0, fall + hump), p: u, run: true) }
    /// 一条路线里先后几段跑，都排在前面了，按时刻找是哪一段
    func running(_ t: Double) -> Lap? { guard let r = run else { return nil }; return (laps ?? [r]).first { t >= $0.t0 && t < $0.t1 } }
    func lap(_ r: Lap) { run = r; laps = (laps ?? []).filter { $0.t1 <= r.t0 + 0.01 } + [r] }
    /// 逐点轨迹，从现在的值和速度接起
    func lane(_ n: Ch, _ t0: Double, _ y0: [Double], _ l: Double = 9) { var y = y0; let k = tr[n], N = y.count - 1, r0 = k.rate(t0, 1e-3), off = k.at(t0) - y[0], r = r0 - (y[1] - y[0]) / DT; k.hold(t0); for i in 0...N { let u = Double(i) * DT; y[i] += (off + (r + l * off) * u) * exp(-l * u) }; k.curve(t0, t0 + Double(N) * DT, y, DT) }
    /// 从 t 起，用某种步态沿现在的朝向跑 dist 那么远，已有的速度接着用。o.exit：不停下，收到这个速度就交给后面的走路，dist 不看。
    /// o.cut：不刹，跑到步子的这一拍、走完 dist 就交给下一段；o.from：从一次落地接着跑
    @discardableResult func dash(_ name: String, _ dist: Double, _ o: Ask = Ask()) -> Plan {
        let cur = running(t), from = o.from, cut = o.cut != nil; seize(t, from != nil || (cur != nil && cur!.d == dir)); let g = GAITS[name]!, t0 = t, d = dir, stv = navAt(t0).v, v0 = from?.V ?? (stv >= 2 ? stv : 0), rest = v0 == 0, prep = rest ? g.prep / or(o.v, 1) : 0, tA = t0 + prep, back = rest ? g.back : 0, D = dist + back, was = running(t0)
        let phi0 = from?.phi ?? (was != nil && was!.g == name ? was!.phi0 + (t0 - was!.tA) / was!.T : g.phi0), base0 = floor(phi0), T = g.T, fast = g.v * clamp(or(o.v, 1), 0.8, 1.2), exit = o.exit ?? 0, exits = exit != 0, last0 = o.cut ?? g.end, brake = cut ? 0 : exits ? 0.32 : g.brake, REACH = glide(1, g.soft)
        var n = 0.0, ts = 0.0, Vx = 0.0
        while true { let end = base0 + n + last0; if end >= phi0 + 0.3 { ts = (end - phi0) * T; let ra = min(g.ramp, ts); Vx = exits ? fast : (D - v0 * ra / 2) / (ts - ra / 2 + brake * REACH); if Vx <= fast || n > 60 { break } }; n += g.every }
        let V = max(Vx, 40), phiS = base0 + n + last0, ra = min(g.ramp, ts), amp = clamp(V / g.v, 0.5, 1.08), tS = tA + ts, tE = tS + brake, N = Int(ceil((tE + (cut ? 0 : 0.5) - t0) / DT)), x0 = at(.x, t0), z0 = at(.z, t0), z1 = depth(o.z ?? z0)
        func go(_ t: Double) -> Double { let a = t - tA; if a <= 0 { return -back * smooth((t - t0) / or(prep, 1)) }; let u = min(a, ts); var s = -back + v0 * u + (V - v0) * (u < ra ? ra * area(u / ra) : u - ra / 2); if t > tS { s += cut ? V * (t - tS) : exit * (t - tS) + (V - exit) * brake * glide((t - tS) / brake, g.soft) }; return s }
        func phase(_ t: Double) -> Double { phi0 + (t - tA) / T }; func when(_ phi: Double) -> Double { tA + (phi - phi0) * T }; func speed(_ t: Double) -> Double { (go(t + 0.005) - go(t - 0.005)) / 0.01 }
        func on(_ t: Double) -> Double { ease((t - tA + 0.04) / 0.2) * (1 - ease((t - tS) / 0.2)) }; func pre(_ t: Double) -> Double { rest ? ease((t - t0) / (prep * 0.85)) * (1 - ease((t - tA) / 0.18)) : 0 }; func sk(_ t: Double) -> Double { ease((t - tS) / 0.17) * (1 - ease((t - tE + 0.12) / 0.42)) * (exits ? 0 : amp) }
        let S = POSE.stand; func Y(_ f: (Double) -> Double) -> [Double] { (0...N).map { f(t0 + Double($0) * DT) } }
        lane(.x, t0, Y { x0 + d * go($0) }, 12); lane(.z, t0, Y { lerp(z0, z1, ease(($0 - tA) / (tE - tA))) }, 6); for c in [Ch.yawC, .yawP] { lane(c, t0, Y { _ in d > 0 ? YAW : PI - YAW }, 9) }
        for c in g.chs { let s0 = S[c], w = g.wave[c], b = g.base[c] ?? 0, cr = g.crouch[c] ?? 0, sn = g.sink[c] ?? 0; lane(c, t0, Y { t in s0 + on(t) * ((w != nil ? cyc(w!, phase(t)) * amp : 0) + b) + pre(t) * cr + sk(t) * sn }, 14) }
        var lift: [Foot: Double] = [:]; func ahead(_ c: Double) -> Double { cut ? d * V * max(0, c - tS) : 0 } // 轨道只排到交接那一刻，再往后按匀速算
        for f in FEET { let w = g.feet[slot(f, d)]!, td = w[0], du = w[1], bias = w[2], last = lastStep(f); var lo: Double?; let m = floor(phi0) - 1
            for j in 0..<4 { let i = m + Double(j); if i + td <= phi0 + 1e-6 && phi0 < i + td + du { lo = i + td + du } }
            var a = max(when(lo ?? phi0 + (f.front ? 0.03 : 0.05) + (isNear(f, d) ? 0 : 0.04)), last.b), p = last.q
            func land(_ q: Double) -> P2 { let c = when(q + du / 2), h = home(f, c); return P2(inside(h[0] + ahead(c) + d * bias * amp), h[1]) }
            if from != nil && last.b > t0 && (last.leap != nil || last.air) { var q = floor(phi0) + td; while q < phi0 + 0.05 { q += 1 }; last.b = when(q); p = land(q); last.q = p; a = when(q + du) } // 还没落下的脚：就落在它本来该落的那一拍
            else if last.swing != nil && last.b > t0 + 0.08 { let m = last.b + du * T / 2, h = home(f, m), x = inside(h[0] + ahead(m) + d * bias * amp); if abs(x - last.q[0]) > 60 { p = P2(x, h[1]); setDown(f, t0, last.b, p) } } // 接着跑但快慢变了：悬着的脚改落到现在这个速度该落的地方
            for guardN in 0..<80 { let k0 = g.k[f], kick = guardN > 0 ? k0 : P2(min(k0[0], g.first), min(k0[1], g.first)); var q = floor(phase(a)) - 1 + td; while q < phase(a) + 0.2 { q += 1 }
                let b = when(q), fin = !cut && q >= phiS - 1e-6; var stop = home(f, exits ? b + 0.3 : tE + 9); let w = exits ? 0 : g.slide[f.front ? 0 : 1] * amp; let ld = fin ? P2(inside(stop[0] - d * w), stop[1]) : land(q); stop[0] = inside(stop[0])
                if cut && q > phiS + 0.1 { lift[f] = a; break }
                var sw = Swing(h0: 0, H: g.lift[f] * lerp(0.7, 1, amp) * clamp((b - a) / (T * 0.4), 0.4, 1), e: g.crest[f], m0: P2(-d * speed(a) * kick[0], 0), m1: P2(-d * speed(b) * (fin ? 0.3 : kick[1]), 0)); if cut && b > tS { sw.B = P2(at(.x, b) + ahead(b), at(.z, b)) }
                steps[f].append(Step(a: a, b: b, p: p, q: ld, swing: sw)); if fin { if w > 1 { steps[f].append(Step(a: b, b: max(b + 0.12, tE - 0.04), p: ld, q: stop, slide: true)) }; break }; a = when(q + du); p = ld } }
        gazeRun(t0, tE, d); st(g.label, t0, tE + g.rise, nil, true); nav = nil; let tN = t0 + Double(N) * DT; lap(Lap(g: name, t0: t0, tA: tA, t1: cut ? tN : tE, T: T, phi0: phi0, d: d)); self.phase = exits ? 0.24 : 0 // 收成走以后马上迈下一步
        t = cut ? tN : exits ? tE - DT : tE + g.rise; if cut { hot = Hot(V: V, lift: lift) }; return self }
    /// 正跑着，要走去同一个方向的 X：收小步子落成走，不停下。太近或方向不对返回 false
    func easeOff(_ T: Double, _ X: Double) -> Bool { let r = running(T)!, v = abs(tr.x.rate(T, 1e-3)); if !((X - at(.x, T)) * r.d > v * 0.5 + 320) { return false }; t = T; dir = r.d; var o = Ask(); o.exit = WALKS["行走"]!.v * pace; dash(GAITS[r.g]!.down, 0, o); return true }
    /// 从 T 起，脚和朝向归接下来的跑或掉头：排着还没迈的步子、没转完的身子都作废，不让身子先走、脚在后面等
    @discardableResult func seize(_ T: Double, _ flow: Bool = false) -> Plan {
        for c in [Ch.yawC, .yawP] { tr[c].coast(T, BLEND[c]![0]) }
        for f in FEET { steps[f] = steps[f].filter { $0.a <= T }; let s = lastStep(f), G = home(f, max(s.b, T)); if flow || s.leap != nil || !(s.b - T > 0.2 || (s.b > T && Foundation.hypot(s.q[0] - G[0], s.q[1] - G[1]) > REACHED)) { continue }; setDown(f, T) } // 悬着还要好一会儿才落的、原来的落点已经够不着的，就近落下
        return self }
    /// 正悬着的脚就近落下
    func setDown(_ f: Foot, _ T: Double, _ b0: Double? = nil, _ H: P2? = nil) { let b = b0 ?? T + 0.17, H = H ?? home(f, T + 0.2), h = 1e-3, q = foot(f, T), q0 = foot(f, T - h), v = tr.x.rate(T, h); steps[f].append(Step(a: T, b: b, p: P2(q.x, q.z), q: P2(inside(H[0]), H[1]), swing: Swing(h0: q.h, H: 8, e: 1, m0: P2((q.x - q0.x) / h - v, (q.z - q0.z) / h), B: P2(at(.x, b), at(.z, b))))) }
    /// 不管身子是怎么被带走的：踩着的脚落在后面太远、又没排到马上要迈，就当场补一步，不把腿拉长。一次最多两只离地
    func tread(_ t: Double) {
        if max(at(.w, t), at(.sit, t), sunk(t)) > 0.1 || jumps.contains(where: { t > $0.a - 0.3 && t < $0.b + 0.1 }) { return }; if let r = running(t), t > r.tA { return }
        let now = PerFoot { foot($0, t) }; var up = 0, soon = 0; for f in FEET { if !now[f].lock { up += 1 }; if !now[f].lock || steps[f].contains(where: { $0.a < t + 0.17 && $0.b > t }) { soon += 1 } } // up 正悬着的；soon 还加上这一步落地前就要抬的
        let far = FEET.map { f -> (Foot, Double) in let h = home(f, t + 0.1), q = now[f]; return (f, q.lock ? Foundation.hypot(h[0] - q.x, h[1] - q.z) : 0) }.enumerated().sorted { ($1.element.1, $0.offset) < ($0.element.1, $1.offset) }.map { $0.element }
        for (f, D) in far { if D < REACHED || (D > REACHED * 1.4 ? up > 2 : soon > 1) { return } // 已经拖得离了地的，不等别的脚落
            let b = t + 0.17; if let next = steps[f].first(where: { $0.a > t }), next.a < t + 0.08 { continue }; let q = home(f, b + 0.1)
            steps[f] = steps[f].filter { $0.a <= t || $0.a >= b }; step2(f, t, b, P2(now[f].x, now[f].z), P2(inside(q[0], placeAt(t).deck), q[1])); up += 1; soon += 1 } }
    /// 在已经排好的步子中间插一步，后面那步从这一步的落点起
    func step2(_ f: Foot, _ a: Double, _ b: Double, _ p: P2, _ q: P2) { let i = steps[f].firstIndex { $0.a > a }, s = Step(a: a, b: b, p: p, q: q, lift: 30, y0: footing(steps[f][(i ?? steps[f].count) - 1]), y1: placeAt(a).deck.y, brisk: true); if let i { steps[f][i].p = q; steps[f].insert(s, at: i) } else { steps[f].append(s) } }
    func gazeRun(_ a: Double, _ b: Double, _ d: Double) { let k = tr; k.hy.to(a, a + 0.2, 0); k.look.to(a, a + 0.2, 0); k.ex.to(a, a + 0.08, d * 8).to(b, b + 0.2, 0); k.ey.to(a, a + 0.08, 0); k.nod.to(a, a + 0.1, 0); k.yawH.to(a, a + 0.2, d > 0 ? 0 : PI); k.tilt.to(a, a + 0.2, 0) }
    /// 现在开始刹：要多少秒、还会往前滑多远。快到台沿了就刹得更急
    func braking(_ T: Double) -> (Double, Double) { let g = running(T).map { GAITS[$0.g]! } ?? STEP, vx = tr.x.rate(T, 1e-3), v = abs(vx), s = placeAt(T).deck, x = at(.x, T), left = vx > 0 ? s.x1 - 190 - x : x - s.x0 - 190, tb = max(0.16, min(clamp(g.brake * v / g.v, 0.22, 0.5), left / or(v * glide(1, g.soft), 1))); return (tb, v * tb * glide(1, g.soft)) }
    /// 跑到一半要停：前腿撑出去，屁股沉下来，滑一小段。从此刻的速度和每只脚此刻的位置接过去
    @discardableResult func halt(_ T: Double) -> Plan {
        let r = running(T), k = tr, d = r?.d ?? (cos(at(.yawC, T)) > 0 ? 1 : -1), g = r.map { GAITS[$0.g]! } ?? STEP, v = abs(k.x.rate(T, 1e-3)), h = 1e-3, tb = braking(T).0, amp = clamp(v / g.v, 0.2, 1), tE = T + tb, x0 = at(.x, T), N = Int(ceil((tb + 0.1) / DT)), was = FEET.map { ($0, foot($0, T), foot($0, T - h)) }
        k.x.hold(T); k.x.curve(T, T + Double(N) * DT, (0...N).map { x0 + d * v * tb * glide(Double($0) * DT / tb, g.soft) }, DT); for (c, s) in g.sink { let e = POSE.stand[c]; k[c].to(T, T + 0.18, e + s * amp).to(tE - 0.1, tE + 0.3, e) } // 以站姿为准，连着急停不越叠越短
        for (f, q, q0) in was { steps[f] = steps[f].filter { $0.a <= T }; let hm = home(f, tE + 9), stop = P2(inside(hm[0]), hm[1]), w = g.slide[f.front ? 0 : 1] * amp, land = P2(inside(stop[0] - d * w), stop[1]), off = !q.lock, slot0 = (f.front ? 0 : 0.07) + (isNear(f, d) ? 0 : 0.04); if !off && Foundation.hypot(q.x - stop[0], q.z - stop[1]) < 34 { continue }
            let a = off ? T : T + slot0, b = off ? T + clamp(lastStep(f).b - T, 0.1, 0.17) : a + 0.17, m0 = off ? P2((q.x - q0.x) / h - d * v, (q.z - q0.z) / h) : P2(-d * v * 0.7, 0)
            steps[f].append(Step(a: a, b: b, p: P2(q.x, q.z), q: land, swing: Swing(h0: q.h, H: off ? 12 : 44, e: 1, m0: m0, m1: P2(-d * v * 0.15, 0)))); if w > 1 { steps[f].append(Step(a: b, b: max(b + 0.1, tE), p: land, q: stop, slide: true)) } }
        st("急停", T, tE + 0.1); run = nil; laps = nil; nav = nil; dir = d; t = tE + (r != nil ? 0.1 : 0); return self }
    /// 正往反方向走，要冲过来：侧着身就急停；掉头掉到一半的不用等停稳，直接接着拧。now：哪怕在跑也不收步，带着这一刻的速度交出去
    func about(_ T: Double, _ now: Bool = false) { if !now && (running(T) != nil || abs(abs(cos(at(.yawC, T))) - cos(0.3)) < 0.06) { stop(T, true) } else { cutAt(T); nav = nil; run = nil; laps = nil; t = T; for c in [Ch.x, .z] { cutBlend(c, T) } } } // 脚底下的惯性滑完，不一帧刹死
    /// 按这条通道自己的快慢停下来
    func cutBlend(_ c: Ch, _ T: Double) { if let b = BLEND[c] { tr[c].cut(T, b[0], b.count > 1 ? b[1] : -1e9, b.count > 2 ? b[2] : 1e9) } else { tr[c].cut(T, 0.35) } }
    /// 急着去够 x1：转身转到一半的，不朝原来那边收步，当场从半路拧向它；剩得越少拧得越快
    @discardableResult func swing(_ T: Double, _ x1: Double) -> Plan { about(T); let s = or(sign(x1 - at(.x, T)), dir), left = abs((s < 0 ? PI - YAW : YAW) - at(.yawC, T)); if t == T && left > 0.3 { dir = -s; wheel(0.3 + 0.12 * left, 0.45) }; return self }
    /// 压低身子掉头：头先甩过去，胸、胯先后跟上，身体向新方向倾，脚小步快换。D 秒。turns：另加几整圈，转完由叫的人减掉（unwind）
    @discardableResult func wheel(_ D: Double, _ deep: Double = 1, _ turns: Double = 0) -> Plan {
        seize(t); let a = t, k = tr, d = dir, n = -d, to = (d < 0 ? YAW : PI - YAW) + 2 * PI * turns, S = POSE.stand, x = k.x.end; headTurn(a + 0.02, n); k.hy.to(a, a + 0.16, n * 0.75).to(a + D * 0.62, a + D * 1.05, 0)
        k.yawC.to(a, a + D * 0.74, to); k.yawP.to(a + D * 0.2, a + D * 0.98, to); for (c, v) in [(Ch.hC, -36.0), (.hP, -42), (.headU, -6)] { k[c].to(a, a + D * 0.32, S[c] + v * deep).to(a + D * 0.72, a + D * 1.1, S[c]) }; k.tail.to(a, a + D * 0.4, 0.55).to(a + D * 0.7, a + D * 1.2, 1)
        for (c, v, u) in [(Ch.wCx, 26.0, 0.1), (.wPx, 30, 0.28)] { k[c].to(a + D * u, a + D * (u + 0.3), n * v * deep).to(a + D * (u + 0.36), a + D * 1.08, 0) }; k.roll.to(a, a + D * 0.4, k.roll.end - 9 * deep).to(a + D * 0.6, a + D, 0); k.x.to(a, a + D, x + n * 18)
        let e = gait(a + 0.02, a + D * 0.98, D * 0.62, 40, d < 0 ? [.LF, .RF, .RH, .LH] : [.RF, .LF, .LH, .RH]); dir = n; st("急转身", a, max(e, a + D)); t = max(e, a + D); return self }
    /// 去世界坐标 x1：不朝那边就先掉头。已经在同方向跑、走着就直接加速
    @discardableResult func runTo(_ name: String, _ x1: Double, _ o: Ask = Ask()) -> Plan {
        let g = GAITS[name]!; var x = at(.x, t), s = or(sign(x1 - x), dir); if navAt(t).v >= 2 && s != dir { about(t) }; x = navAt(t).v >= 2 ? at(.x, t) : tr.x.end; s = or(sign(x1 - x), dir); if abs(x1 - x) < g.min { if navAt(t).v >= 2 { about(t) }; return self } // 太近，跑不起来：正动着就停稳
        if s != dir { wheel(g.wheel / or(o.v, 1), g.soft ? 0.45 : 1) }; dash(name, abs(x1 - at(.x, t)), o); if let f = o.face, f != 0, f != dir { wheel(g.wheel, 0.45) }; return self }
}
