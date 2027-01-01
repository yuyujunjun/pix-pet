// 连续通道：注意、情态、反射。目标值随时改，按先耳、再眼、再头的次序跟上去，叠在动作之上。
// 动作自己在用眼睛时（扑球盯球）注意让开，做完自动接回。按固定 1/60 秒推进，同样的输入必得同样的结果
import Foundation
private let H = 1.0 / 60, KEEP = 2.0
private enum D: Int, CaseIterable { case a, ah, ex, ey, gx, hdy, hdx, roll, pup, earA, earB, squint, blink, mad, lash, tip, tailF, sink, sway, happy, hy, pit, still, own, eye, puff, sad, whisk, smile } // still：耳尾眼听大脑的（0 听动作自己的）；own：这会儿爪子抹着耳朵；eye：瞪圆，不眨
private struct Vec { var s = [Double](repeating: 0, count: D.allCases.count); subscript(_ d: D) -> Double { get { s[d.rawValue] } set { s[d.rawValue] = newValue } } }
/// 六种表情。只动眼皮、瞳孔、耳朵、胡须、嘴角
private let MIEN: [D] = [.pup, .sad, .mad, .squint, .happy, .blink, .eye, .earA, .earB, .whisk, .smile]
private let FACES: [String: [D: Double]] = [
    "plead": [.pup: 1, .sad: 0.62, .earA: 0.5, .earB: 0.42, .whisk: -0.25, .smile: -0.35], "anxious": [.pup: -0.25, .eye: 1, .earA: 0.12, .earB: 0.55, .whisk: 1, .smile: -0.5],
    "smug": [.pup: -0.55, .squint: 0.62, .earA: 0.12, .earB: 0.12, .whisk: 0.35, .smile: 1], "letdown": [.pup: 0.1, .sad: 1, .squint: 0.3, .earA: 1, .earB: 1, .whisk: -1, .smile: -1],
    "cross": [.pup: -0.7, .mad: 0.95, .earA: 0.72, .earB: 0.8, .whisk: -0.7, .smile: -0.8], "curious": [.pup: 1, .eye: 1, .earA: -0.95, .earB: -0.95, .whisk: 1, .smile: 0.4]]
/// 每条跟到目标要多久
private let TAU: Vec = { var v = Vec(); let t: [D: Double] = [.happy: 0.1, .a: 0.09, .ex: 0.07, .ey: 0.07, .ah: 0.2, .gx: 0.2, .hy: 0.2, .pit: 0.22, .hdy: 0.28, .hdx: 0.34, .roll: 0.4, .pup: 0.35, .earA: 0.11, .earB: 0.11, .squint: 0.4, .blink: 0.3, .mad: 0.3, .lash: 0.35, .tip: 0.4, .tailF: 0.4, .sink: 0.8, .sway: 0.4, .still: 0.25, .own: 0.12, .eye: 0.1, .puff: 0.9, .sad: 0.16, .whisk: 0.14, .smile: 0.16]; for (k, x) in t { v[k] = x }; return v }()
private let HEADISH: Set<D> = [.ah, .gx, .hy, .pit, .hdx, .hdy]
/// 要看画面上偏 (dx, dy) 的地方：眼、脸、头各转多少。d 朝向
struct Aim { var ex, ey, gx, hy, pit, hdy, hdx: Double }
func aimHead(_ dx: Double, _ dy: Double, _ d: Double) -> Aim {
    var o = Aim(ex: 11 * tanh(dx / 130), ey: dy < 0 ? -11 * tanh(-dy / 90) : 10 * tanh(dy / 110), gx: 24 * tanh(dx / 170), hy: 0.58 * tanh(dx / 230), pit: dy < 0 ? -0.4 * tanh(-dy / 240) : 0.32 * tanh(dy / 200), hdy: dy < 0 ? 44 * tanh(-dy / 260) : -34 * tanh(dy / 200), hdx: 22 * tanh(d * dx / 260))
    let c = 1 / max(1, Foundation.hypot(o.hy / 0.58, o.pit / 0.4)); o.hy *= c; o.pit *= c; return o } // 斜着看时两个方向合起来不超限
/// 头在画面上的位置和歪头（度）
func headAt(_ p: Pose) -> P3 {
    let v = p.v, m = cos(v.yawC) > 0 ? -1.0 : 1.0, w = clamp(v.w), wf = w * w * (3 - 2 * w) * w, h = v.h, f = clamp(v.flopH), off = m * p.rf.x - REFX, R = P2(lerp(310 - 17 * h, 292, f), lerp(462 - 169 * h - 6 * p.b, 470, f))
    let x = m * (lerp(m * p.head[0], R[0] + off, wf) - v.hdx), y = lerp(G + K * p.head[1] - p.head[2], R[1] + K * (p.rf.z - 26), wf) + wf * (6 * v.nod - 8 * p.at.head) - v.hdy
    return P3(x, y, (-3 - 14 * v.tilt + 3 * h) * p.q + m * (v.roll - 72 * v.flopH)) }

final class Driver { fileprivate var v = Vec(), d = Vec(), log: [(t: Double, v: Vec)] = []; var t: Double, glT = 0.0, glOn = false, r: Int, moved = 0.0, lastKind = 0, last = P2(0, 0), fast = 0.0, spd = 0.0, head: P2?, key = "", hx = 0.0, pupWas: Double?, pupUp = false
    init(_ seed: Int32, _ t: Double) { r = seed == 0 ? 11 : Int(seed); self.t = t }
    func rnd() -> Double { r = (r * 16807) % 2147483647; return Double(r) / 2147483647 } }

extension Plan {
    func headTop(_ t: Double) -> P2 { let h = headAt(pose(t)), a = h[2] * PI / 180; return P2(h[0] + 116 * sin(a), h[1] - 116 * cos(a) - at(.fl, t)) }
    func driveOn(_ t: Double) { if ds == nil { ds = Driver(seed, t) } }
    /// 情态给动作的默认强弱快慢
    func manner() -> Mod { guard let m = mood else { return Mod() }; let x = 1 + (m.arousal - 0.4) * 0.5 - m.sleepy * 0.35; return Mod(k: clamp(x, 0.5, 1.3), v: clamp(x - m.doubt * 0.15, 0.65, 1.35)) }
    /// 推进到 t。doing：手头有没有事，nil 没有，true 是自己管眼睛的动作
    func drive(_ t: Double, _ doing: Bool?) {
        guard let s = ds else { return }; s.t = max(s.t, t - 2) // 隔很久才推进一次时，只补最后两秒
        while s.t + H <= t + 1e-9 { s.t += H; driveStep(s, doing); s.log.append((s.t, s.v)) }
        var n = 0; while s.log.count - n > 2 && s.log[n].t < t - KEEP { n += 1 }; if n > 30 || (n > 0 && s.log.count > 400) { s.log.removeFirst(n) } }
    private func driveStep(_ s: Driver, _ doing: Bool?) {
        let t = s.t, E = mind, m = mood ?? Mood(), d = dir, pose = goal.pose, dead = pose == "flat", out = POSE[pose].blink == 1, up = pose == "stand"; var to = Vec(), side = 0.0
        // —— 注意 ——
        let you = E?.you ?? false, q = you ? nil : E?.target, w = you || q != nil ? clamp(E!.w) : 0, glance = E?.glance ?? 0, kind = you ? 1 : q != nil ? 2 : 0
        if kind != s.lastKind { s.moved = t }; let step = q != nil && s.lastKind == 2 ? Foundation.hypot(q![0] - s.last[0], q![1] - s.last[1]) / H : 0; s.lastKind = kind; if let q { s.last = q }
        let sp = min(step, 9000) * 0.12 + s.spd * 0.88; s.fast = max(s.fast * exp(-H / 0.35), clamp((sp - 500) / 1400)); s.spd = sp // 晃得多快：越快瞳孔越大、耳朵越竖
        let age = t - s.moved, exs = tr.ex.ep[tr.ex.ep.count - 1].s; var own = false
        if let doing, exs.contains(where: { $0.b > t }) { own = doing || ["张望", "嗅闻", "试探", "犹豫"].contains(where: stateAt(t).name.contains) } // 动作自己在用眼睛时，注意先让开；走路途中随便瞟的那几眼不算
        var look = w; if E != nil && glance > 0 { if t >= s.glT { s.glOn.toggle(); let g = clamp(glance); s.glT = t + (s.glOn ? 0.28 + 0.4 * s.rnd() * (0.5 + g) : (0.5 + 1.5 * s.rnd()) * (1.35 - g)) }; look = s.glOn ? w : 0 }
        let lookAt = you && look > 0.15 && !own && !out && age > 0.1
        if lookAt && !(eyeOn.map { $0.e > t } ?? false) { let l = Look(glance > 0 || w < 0.5 ? .glance : .look, a: t, e: 1e9, nb: true); eyeOn = l; looks.append(l) } else if !lookAt, let l = eyeOn, l.e > t { l.e = t }
        if you { let f = w * clamp(1 - age / 0.45); to[.earA] += 0.6 * f - 0.14 * w; to[.earB] += 0.6 * f - 0.14 * w; to[.pup] += 0.85 * w * w } // 你：两只耳朵先一起动
        if let q, w > 0 {
            let key = "\(dir)\(pose)\(jsRound(goal.x))"; if s.head == nil || s.key != key { s.head = headTop(t) + P2(0, 116); s.hx = s.head![0] - at(.x, t); if t > or(moveTill, 0) { s.key = key } } // 头的平常位置，换姿势后重量一次
            let dx = q[0] - at(.x, t) - s.hx, dy = q[1] - s.head![1], hd = look * clamp((w - 0.15) / 0.3), A = aimHead(dx, dy, d); side = dx > 0 ? 1 : -1
            if age > 0.06 || glance > 0 { to[.a] = own ? 0 : clamp(look * 4); to[.ex] = A.ex; to[.ey] = A.ey }
            if age > 0.16 { to[.ah] = own ? 0 : clamp(hd); to[.gx] = A.gx; to[.hy] = A.hy; to[.pit] = A.pit; if !own { to[.hdy] = A.hdy * hd; to[.hdx] = A.hdx * hd; to[.roll] = clamp(dx * d * 0.01, -4, 6) * hd * clamp((w - 0.75) * 4) } }
            to[.pup] += 0.75 * w * w * (glance > 0 ? 0.5 : 1) + 0.7 * s.fast; to[.earA] -= 0.25 * s.fast; to[.earB] -= 0.25 * s.fast
            let e: D = side == d ? .earA : .earB, o: D = e == .earA ? .earB : .earA, first = clamp(1 - age / 0.5); to[e] += w * (0.6 * first + (out ? 0.45 : 0) - (out ? 0 : 0.2) * (1 - first)); to[o] -= out ? 0 : 0.16 * w // 近的一只耳朵先转过去，再一起竖直
            if up || w > 0.8 { to[.tip] += 0.5 * clamp((w - 0.7) / 0.3) } }
        // —— 情态 ——
        let joy = clamp(m.joy, -1, 1), ar = m.arousal - 0.4, sl = clamp(m.sleepy), db = clamp(m.doubt), good = max(0, joy), sour = max(0, -joy)
        if m.fear > 0 && !out { let f = clamp(m.fear); to[.earA] += 0.85 * f; to[.earB] += 0.8 * f; to[.hdy] -= 34 * f; to[.hdx] -= 20 * f; to[.pup] += 0.9 * f; to[.sink] -= 34 * f } // 警惕：耳朵往后，身子放低，瞳孔放大
        if !out {
            let soft = clamp(good * 1.7), sr = clamp(sour * 1.5); to[.squint] += 0.34 * soft * (1 - max(0, ar)) + 0.3 * sr; to[.roll] += -7 * soft + 2.5 * soft * sin(t * 1.1); to[.hdy] += 5 * soft * sin(t * 1.7); to[.earA] += 0.3 * soft + sr * 0.95; to[.earB] += 0.26 * soft + sr * 0.88
            if good > 0.32 && !own && (m.signs == nil || m.signs!.sign == "content") { let c = (t * 0.2 + Double(seed % 97) / 97).truncatingRemainder(dividingBy: 1), on = 0.3 + 0.4 * clamp((good - 0.32) * 2.2); if c < on { to[.blink] += 1; to[.happy] = 1 } } // 舒服得把眼睛眯成一道弯，过一会儿再睁开
            to[.mad] += clamp((sour - 0.12) * 1.7); to[.lash] += (0.75 * sour + 0.12 * max(0, ar)) * (up ? 0.6 : 1); to[.tip] += 0.45 * good; to[.hdy] += -10 * sour + 6 * good; to[.tailF] += clamp(sour * 2.5 + max(0, good - 0.3) * 3)
            to[.pup] += ar > 0 ? ar * 1.4 : ar * 0.6; to[.earA] -= 0.3 * max(0, ar); to[.earB] -= 0.3 * max(0, ar); to[.hdy] += ar > 0 ? ar * 34 : ar * 46; to[.squint] += 1.25 * max(0, -ar); to[.sink] += -14 * max(0, -ar)
            if sl > 0 { let n = 0.5 + 0.5 * sin(t * 0.9), dip = sl * (0.35 + 0.65 * n * n); to[.blink] += clamp(sl * 0.6 + sl * 0.5 * n * n * n); to[.hdy] -= 40 * dip * sl; to[.earA] += 0.35 * dip; to[.earB] += 0.4 * dip; to[.roll] += 5 * sl * sin(t * 0.45); to[.pup] -= 0.3 * sl }
            if db > 0 { let u = sin(t * 1.9) + 0.5 * sin(t * 3.1 + 1); to[.sway] = 9 * db * sin(t * 1.9); to[.gx] += 10 * db * (u > 0 ? 1 : -1); to[.ah] = max(to[.ah], 0.55 * db); to[.earA] += 0.28 * db * max(0, u); to[.earB] += 0.28 * db * max(0, -u); to[.hdy] += 6 * db; to[.tip] += 0.5 * db; if to[.a] == 0 && !own { to[.a] = 0.7 * db; to[.ex] = 9 * (u > 0 ? 1 : -1) } } }
        if out && !dead { let fr = clamp(m.fear); to[.earA] += 0.8 * fr + 0.3 * good + 0.8 * sour; to[.earB] += 0.55 * fr + 0.2 * good + 0.6 * sour; to[.hdy] -= 6 * fr; to[.tailF] += fr + clamp((good - 0.3) * 2 + sour * 2); to[.tip] += 0.8 * good; to[.lash] += 0.4 * sour; to[.roll] += 6 * good * sin(t * 0.5) } // 睡着时只剩尾巴尖、耳朵和头的一点点动
        var tau = TAU
        if let g = m.signs { func loud(_ x: Double) -> Double { x > 0.4 ? x : 0 } // 睡着时只有听见动静才动耳朵
            if g.puff != 0 { tau[.puff] = 0.16 } // 毛一下子炸开，慢慢平下去
            to[.still] = 1; to[.puff] = clamp(g.puff); to[.own] = g.own ? 1 : 0; to[.earA] = out ? loud(g.a) : g.a; to[.earB] = out ? loud(g.b) : g.b; to[.tip] = out ? 0 : g.tip; to[.lash] = out ? 0 : g.lash; to[.tailF] = out || up ? 0 : g.out
            if !out { to[.pup] = g.pup; if g.pup != s.pupWas { s.pupUp = g.pup > (s.pupWas ?? 0); s.pupWas = g.pup }; tau[.pup] = s.pupUp ? 0.14 : 0.6 // 放大快，收缩慢
                to[.eye] = clamp(g.eye * 1.2); if g.sign != "content" { to[.squint] = 0; to[.happy] = 0; if g.sign != "cross" { to[.mad] = 0 }; if !g.drowsy { to[.blink] = 0 } } } }
        if let f = m.face, !out, let F = FACES[f.name] { let w = clamp(f.w); for n in MIEN { to[n] = lerp(to[n], F[n] ?? 0, w) } } // 大脑点名要的表情盖过平常的
        let hop = jumps.contains { $0.a - 1.5 < t && $0.b > t }; if hop { to[.blink] = 0; to[.squint] = 0; to[.happy] = 0; if m.signs == nil { to[.pup] = max(to[.pup], 0.35) } } // 起跳前到落地：睁着眼看落点
        for n in D.allCases { // 临界阻尼跟随
            let tu = hop && (n == .blink || n == .squint || n == .happy) ? 0.07 : tau[n] * (HEADISH.contains(n) ? 1 - 0.45 * s.fast : 1), w = 2.2 / tu, x = s.v[n] - to[n], e = exp(-w * H), q = (s.d[n] + w * x) * H; s.v[n] = to[n] + (x + q) * e; s.d[n] = (s.d[n] - w * q) * e } }

    /// 求姿势时把连续通道加上去
    func driveInto(_ v: inout V, _ t: Double) {
        guard let L = ds?.log, !L.isEmpty, t >= L[0].t - H else { return }
        let i = min(L.count - 1, max(0, Int(floor((t - L[0].t) / H)))), j = min(L.count - 1, i + 1), u = j == i ? 0 : clamp((t - L[i].t) / (L[j].t - L[i].t)); func g(_ n: D) -> Double { let x = lerp(L[i].v[n], L[j].v[n], u); return abs(x) < 1e-4 ? 0 : x }
        let e = clamp(g(.a)), free = 1 - clamp(v.aim), h = clamp(g(.ah)) * free // 嘴、爪正对准东西的时候头归那个动作管
        v.ex = lerp(v.ex, g(.ex), e); v.ey = lerp(v.ey, g(.ey), e); v.gx = lerp(v.gx, g(.gx), h); v.hy = lerp(v.hy, g(.hy), h); v.pit = lerp(v.pit, g(.pit), h); v.att = h
        v.hdy += g(.hdy) * free; v.hdx += g(.hdx) * free; v.roll += g(.roll) * free; v.squint += g(.squint); v.mad += g(.mad); v.lash += g(.lash); v.tip += g(.tip); v.sad += g(.sad); v.whisk += g(.whisk); v.smile += g(.smile); v.puff = max(v.puff, g(.puff)); v.happy = max(v.happy, g(.happy))
        let st = clamp(g(.still)), mine = 1 - st * (1 - clamp(g(.own))), wide = clamp(g(.eye)); v.still = st // 听大脑的时候，动作自带的耳朵和瞳孔让开
        v.flatA = clamp(v.flatA * mine + g(.earA), -0.5, 1.4); v.flatB = clamp(v.flatB * mine + g(.earB), -0.5, 1.4); v.pup = clamp(v.pup * (1 - st) + g(.pup), -1, 1); v.blink *= 1 - wide; v.squint *= 1 - wide; v.blink = clamp(v.blink + g(.blink) * (1 - v.blink))
        v.tailF = clamp(v.tailF + g(.tailF) * clamp((max(v.w, v.sit) - 0.5) / 0.4)); v.hC += g(.sink) + abs(g(.sway)) * 0.3; v.x += g(.sway) * (1 - v.sit * 0.5) * clamp(1 - 2 * v.w) }

    /// 听见 hear、惊 startle、被球碰 bump、眨眼 blink、被摸被戳 touch：当帧叠加，锁定中也有效
    func reflex(_ kind: String, _ T: Double, _ q: Reflex, _ pose: String) {
        let asleep = pose == "sleep" || pose == "flat", s = or(q.side, dir), f = -s * dir // f：相对朝向，1 被推向前
        switch kind {
        case "hear": let e = earOf(s); lay(e, T, [[0.09, 0.95, out], [0.4, 0.5], [0.8, 0]]); lay(e == .flatA ? .flatB : .flatA, T, [[0.14, 0], [0.24, 0.45], [0.5, 0]])
        case "startle": earsLay(T, [[0.07, 1, out], [0.3, 0.7], [0.8, 0]]); lay(.pup, T, [[0.08, 1, out], [0.9, 0.8], [1.5, 0]]); if asleep { return }
            lay(.hdy, T, [[0.09, -34, out], [0.35, 14], [0.9, 0]]); lay(.hdx, T, [[0.09, -26, out], [0.5, -10], [1, 0]]); lay(.hC, T, [[0.09, -26, out], [0.4, 4], [0.8, 0]]); if pose != "stand" { lay(.tailF, T, [[0.3, 1, out], [0.9, 1], [1.5, 0]]) }
        case "bump": let k = min(1.5, q.k ?? 1); lay(earOf(s), T, [[0.07, 0.85 * k, out], [0.2, 0.4 * k], [0.55, 0]]); if asleep { return }
            if at(.blink, T) < 0.1 { lay(.blink, T, [[0.05, 1, out], [0.1, 1], [0.2, 0]]) }
            lay(.hdx, T, [[0.09, f * 15 * k, out], [0.24, f * 9 * k], [0.6, 0]]); lay(.hdy, T, [[0.09, -7 * k, out], [0.24, -4], [0.46, -26], [1.15, -26], [1.6, 0]]); lay(.roll, T, [[0.09, f * 5 * k, out], [0.26, 0], [0.5, -f * 5], [1.15, -f * 5], [1.6, 0]])
            lay(.ex, T, [[0.16, 0], [0.22, s * 9], [1.2, s * 9], [1.32, 0]]); lay(.ey, T, [[0.16, 0], [0.22, 9], [1.2, 9], [1.32, 0]]); if pose == "stand" || pose == "sit" { lay(.x, T, [[0.1, -s * 7 * k, out], [0.4, 0]]); lay(.hC, T, [[0.09, -9 * k, out], [0.4, 0]]) }; lay(.pup, T, [[0.2, 0.5, out], [1.2, 0.4], [1.7, 0]])
        case "blink": if !asleep { lay(.blink, T, [[0.07, 1], [0.11, 1], [0.2, 0]]) }
        case "touch": let k = min(1.7, q.k ?? 0.6), zz = pose == "sleep"; earsLay(T, [[0.05, min(1.25, 1.05 * k), out], [0.18, 0.5 * k], [0.42, 0]]); if pose == "flat" { return } // 头先让、胸跟着、耳朵后压，再弹回来略过一点
            let z = (zz ? 0.35 : 1) * k; lay(.hdx, T, [[0.08, f * 26 * z, out], [0.13, f * 24 * z], [0.27, -f * 5 * z], [0.38, 0]]); lay(.hdy, T, [[0.08, -13 * z, out], [0.14, -11 * z], [0.34, 0]]); lay(.roll, T, [[0.08, f * 8 * z, out], [0.13, f * 7 * z], [0.27, -f * 2 * z], [0.38, 0]]); if zz { return }
            if pose == "stand" || pose == "sit" { lay(.x, T, [[0.08, -s * 9 * k, out], [0.13, -s * 9 * k], [0.3, s * 1.5 * k], [0.4, 0]]); lay(.hC, T, [[0.08, -12 * k, out], [0.15, -10 * k], [0.36, 0]]) }
            let sour = clamp((k - 0.9) * 1.2 - 0.8 * q.joy); if sour > 0.15 { lay(.mad, T, [[0.12, 0], [0.24, 0.7 * sour, out], [0.8, 0.5 * sour], [1.2, 0]]) }; if at(.blink, T) < 0.1 { lay(.blink, T, [[0.1, 0], [0.17, 0.9], [0.21, 0.9], [0.32, 0]]) }; if k > 0.8 { lay(.pup, T, [[0.1, 0], [0.2, 0.6 * min(1.3, k), out], [0.9, 0]]) }
        default: break } }
}
struct Reflex { var side: Double?, k: Double?, joy = 0.0 }
