// 馋。叫、立起来扒、舔、嚼、盯着你往那边甩头、领路。写法和动作库一样，只排轨道；目标在哪由外面给：
// q.at 目标的世界 x（没有就是冲着你），q.h 它比脚下这一层高多少（q.up 是这一层有多高），q.hold 做多久，q.times 几下，q.style 哪一种。
// 叫声不走轨道：记在 plan.voice 里，嘴、头由起止时刻算出来，所以叠在什么上面都行，手头的事被换掉也不会断声
import Foundation
private let STOP = 9003.0, EASE = 9000.0
private let C3 = cos(0.3), CHEST = 148 * cos(0.3) // CHEST：站着时胸口在 goal.x 前面多远
private let CLACK = 7.0 // 磕牙一秒几下：每秒三十张时一下占四张多，看得清
/// 一次叫几声：[起, 多长, 多响]，秒。长短照真猫的录音，两声至少隔 GAP
private let GAP = 0.8
private let CRIES: [String: [[Double]]] = ["short": [[0, 0.46, 0.8]], "long": [[0, 1, 1]], "many": [[0, 0.46, 0.8], [0.46 + GAP, 0.84, 1]]]
/// 按时间排，同一时刻的保持原来的先后
private func byTime(_ l: [[Double]]) -> [[Double]] { l.enumerated().sorted { ($0.element[0], $0.offset) < ($1.element[0], $1.offset) }.map { $0.element } }

extension Plan {
    /// 每帧：追着看、嘴凑过去、叫，叠到这一刻的通道上
    func voiceInto(_ v: inout V, _ t: Double) {
        if let c = chase { led(c, x: v.x, yawC: v.yawC, fol: v.fol, att: v.att).add(to: &v) }
        bend(&v)
        if v.jig > 0 {
            let j = v.jig * (1 - max(v.n0, v.f0)) * (1 - v.flop); func s(_ x: Double) -> Double { sin(t * 25 + x) }
            v.vb += 0.3 * j * s(0); v.vl += 0.6 * j * max(0, s(1.4)); v.vh += 0.3 * j * s(2); v.nr += 7 * v.jig * s(0); v.fr += 7 * v.jig * s(2); v.whisk += 0.5 * v.jig * sin(t * 41) } // 捂着脸的只抖爪尖
        v.chin = 0
        for q in voice {
            if t < q.a - 0.06 || t > q.b + 0.1 { continue }
            let D = q.b - q.a, u = (t - q.a) / D, on = ease((t - q.a + 0.05) / 0.12) * (1 - ease((t - q.b + 0.1) / 0.16))
            let o = on * (lerp(1, 0.4, ease((u - 0.2) / 0.8)) + (D > 0.6 ? 0.05 * sin(t * 34) * u : 0)) // 一下张大，再慢慢收；拖长的尾上发颤
            if q.kind != nil { // 磕牙：只有下巴一开一合，每一下都合拢，大小不一样；嘴角往后拉。头不动
                let e = clamp((t - q.a) / 0.06) * clamp((q.b - t) / 0.06), n = floor((t - q.a) * CLACK), z = pow(sin(PI * ((t - q.a) * CLACK - n)), 1.3)
                let w = (0.5 + 0.14 * sin(n * 2.4)) * q.k * e * ease(z * 1.15 - 0.1)
                v.yawn = max(v.yawn, w > 0.1 ? w : 0) // 只剩一条缝就当合上，免得糊成一点
                v.sneer = max(v.sneer, 0.4 * e * ease(z * 1.6 - 0.5)) // 快合拢时唇是平的
                v.smile *= 1 - e; continue }
            v.yawn = max(v.yawn, (0.3 + 0.34 * q.k) * o); v.hdy += 17 * q.k * on; v.chin -= 0.17 * q.k * on; v.whisk += 0.5 * on; v.squint = max(v.squint, D > 0.6 ? 0.3 * on : 0)
        }
    }
    /// 嘴凑过去：身子换成够得着那个高度的站法
    private func bend(_ v: inout V) {
        let w = v.sip; guard let c = sip, w > 0 else { return }
        let d = cos(v.yawC) > 0 ? 1.0 : -1.0, S = stance(c.h + c.oh), k = clamp(S.lift) * w
        v.hC += (S.hC - 256) * w; v.hP += (S.hP - 262) * w; v.headU += (S.headU - 112) * w; v.headF += (S.headF - 78) * w; v.pit += S.pit * w; v.cmp += S.cmp * w // 减的是平常站着
        v.x += d * w * (clamp(d * (c.x + c.ox - v.x) - S.d, -70, 70) - S.cmp * C3)
        if k > 0.001 { for (i, p) in PERCH.enumerated() {
            let h = PAWCH[i], q = k / max(k, v[h[0]])
            v[h[1]] = lerp(v[h[1]], p.x, q); v[h[2]] = lerp(v[h[2]], v.hC + p.y, q); v[h[3]] = lerp(v[h[3]], p.r, q); v[h[4]] *= 1 - q; v[h[0]] = max(v[h[0]], k) } }
    }
    /// 姿势都排完了，看嘴还差多少，挪头补上。hdx/hdy 轨道上的一伸一缩是舔的节奏，留着
    func sipInto(_ p: Pose) {
        let w = p.v.sip; guard let c = sip, w > 0 else { return }
        let d = cos(p.v.yawC) > 0 ? 1.0 : -1.0, m = mouthAt(p, c.out), D = d * (c.x + c.ox - m[0]) + at(.hdx, p.t), U = m[1] - (c.sy - c.oh) + at(.hdy, p.t)
        p.v.hdx += clamp(D, -95, 95) * w; p.v.hdy += clamp(U, -95, 95) * w
    }
}
/// 眼、脸、头和身子因为追着看而多挪的
struct Lean { var ex = 0.0, ey = 0.0, gx = 0.0, hy = 0.0, pit = 0.0, roll = 0.0, x = 0.0, hC = 0.0, X = 0.0, Y = 0.0 // X、Y：两只前爪一起挪
    static func + (a: Lean, b: Lean) -> Lean { Lean(ex: a.ex + b.ex, ey: a.ey + b.ey, gx: a.gx + b.gx, hy: a.hy + b.hy, pit: a.pit + b.pit, roll: a.roll + b.roll, x: a.x + b.x, hC: a.hC + b.hC, X: a.X + b.X, Y: a.Y + b.Y) }
    static func * (a: Lean, k: Double) -> Lean { Lean(ex: a.ex * k, ey: a.ey * k, gx: a.gx * k, hy: a.hy * k, pit: a.pit * k, roll: a.roll * k, x: a.x * k, hC: a.hC * k, X: a.X * k, Y: a.Y * k) }
    func add(to v: inout V) { v.ex += ex; v.ey += ey; v.gx += gx; v.hy += hy; v.pit += pit; v.roll += roll; v.x += x; v.hC += hC; v.nx += X; v.fx += X; v.ny += Y; v.fy += Y } }
/// 追着会动的东西：chase 记下排动作时它在哪（x、h）和那时头在哪，ox、oh 是它后来挪开了多少，平滑地跟；fol 轨道说此刻跟几成。at：{ 名字: 它此刻的 x、h }
func trackAimed(_ pl: Plan, _ dt: Double, _ at: [String: (x: Double, h: Double?)], _ t: Double) {
    if let c = pl.chase { if let age = c.age { c.age = age + dt } else { // 换了要跟的：旧的那份偏移接着，平滑收到零
        let x = pl.at(.x, t), yaw = pl.at(.yawC, t), fol = pl.at(.fol, t), att = c.from != nil ? pl.pose(t).v.att : 0
        c.was = (c.from.map { led($0, x: x, yawC: yaw, fol: fol, att: att) } ?? Lean()) + led(c, x: x, yawC: yaw, fol: fol, att: att) * -1; c.age = 0; c.from = nil } }
    let w = 14.0, e = exp(-w * dt)
    func near(_ p: inout Double, _ v: inout Double, _ to: Double) { let z = p - to, q = (v + w * z) * dt; p = to + (z + q) * e; v = (v - w * q) * e }
    for c in [pl.chase, pl.sip] { guard let c else { continue }
        let o = c.id.flatMap { at[$0] }, tx = o.map { $0.x - c.x } ?? c.ox, th = o.map { ($0.h ?? c.h + c.up) - c.up - c.h } ?? c.oh
        near(&c.ox, &c.vx, tx); near(&c.oh, &c.vh, th) }
}
private func follow(_ c: Aimed, _ vx: Double, _ yawC: Double, _ w: Double, _ att: Double) -> Lean {
    if !(w > 0) { return Lean() }
    let d = cos(yawC) > 0 ? 1.0 : -1.0, x = d * c.ox * w, h = c.oh * w
    let A = aimHead(c.x + c.ox - c.hx - (vx - c.px) * (c.eye ? 1 : 0), c.sy - c.oh - c.hy, d), B = aimHead(c.x - c.hx, c.sy - c.hy, d) // 走着叠的：头也在往前走
    let s = w * (1 - (c.eye ? att : 0)) // 只有头跟着看，看着别处时让开
    var o = Lean(ex: (A.ex - B.ex) * s, ey: (A.ey - B.ey) * s, gx: (A.gx - B.gx) * s, hy: (A.hy - B.hy) * s, pit: (A.pit - B.pit) * s, roll: clamp(x * 0.05, -8, 8) * s)
    if c.eye { return o }
    o.x = clamp(c.ox * 0.3 * w, -40, 40); o.hC = clamp(h * 0.22, -60, 22); o.X = clamp(x * 0.8, -62, 70); o.Y = clamp(h * 0.85, -200, 90); return o
}
/// 此刻一共挪多少：跟着的，加上换手时剩下、正在收的
private func led(_ c: Aimed, x: Double, yawC: Double, fol: Double, att: Double) -> Lean { let k = 14 * (c.age ?? 0); return follow(c, x, yawC, fol, att) + c.was * ((1 + k) * exp(-k)) }
/// 纵深 z、离脚下这层 h 高的东西画在屏幕哪一行。瞄准和判定都用这一个；60 是跟前地上的东西
func lineOf(_ z: Double? = nil, _ h: Double = 0) -> Double { G + K * ((z ?? 60) - 34) - h }
/// 嘴离头心多远（屏幕，右和下为正）；out 是 1 就是舌头伸出来、舌面中间那一点，-1 是鼻尖。和 head.js 贴脸的算式相同
func mouthAt(_ p: Pose, _ out: Double = 0) -> P2 {
    let turn = p.turn, pit = p.pitch + p.hgaze, h = headAt(p), r = h[2] * PI / 180 + 5 * sin(turn) * PI / 180
    let x = -7 * p.q + 1.15 * p.face, y = 76 + 30 * out, z = 131 - 9 * out, x1 = x * cos(turn) + z * sin(turn), z1 = z * cos(turn) - x * sin(turn), y1 = y * cos(pit) + z1 * sin(pit)
    return P2(h[0] + x1 * cos(r) - y1 * sin(r), h[1] + x1 * sin(r) + y1 * cos(r))
}
/// 半立着时悬着的前爪：在胸前多远、比胸低多少、爪子角度。先近后远，和 PAWCH 一个次序
private let PERCH: [(c: String, x: Double, y: Double, r: Double)] = [("n", 158, -128, 34), ("f", 192, -96, 30)]
/// 嘴要够到多高，身子就是什么样：贴地低头、站着平伸、踮起来、后腿立起来前爪悬着，之间连着变。
/// 每行：h 目标高 → hC 胸 hP 胯 headU headF 头在胸口上面、前面多少，pit 仰头，cmp 脊背竖起来多少，lift 前爪离地；d 这时嘴在 goal.x 前面多远（t_reach.js 量的）
private let ROWS: [[Double]] = [
    [0, 186, 266, -28, 120, 0.14, 0, 0, 336], [100, 206, 266, 8, 118, 0.04, 0, 0, 334], [200, 238, 264, 60, 130, -0.08, 0, 0, 347], [300, 262, 262, 116, 130, -0.16, 0, 0, 348],
    [400, 300, 258, 156, 126, -0.24, 4, 0, 340], [460, 344, 252, 174, 104, -0.28, 18, 0, 304], [540, 446, 254, 150, 62, -0.2, 50, 1, 214], [640, 540, 262, 150, 34, -0.2, 74, 1, 118]]
struct Reach { var hC, hP, headU, headF, pit, cmp, lift, d: Double }
func stance(_ h: Double) -> Reach {
    let n = ROWS.count - 1; var i = 0; while i < n - 1 && h > ROWS[i + 1][0] { i += 1 }
    let a = ROWS[max(0, i - 1)], b = ROWS[i], c = ROWS[i + 1], e = ROWS[min(n, i + 2)], u = clamp((h - b[0]) / (c[0] - b[0])), D = c[0] - b[0]
    func lim(_ x: Double, _ y: Double) -> Double { x * y <= 0 ? 0 : 2 * x * y / (x + y) }
    func at(_ j: Int) -> Double {
        func s(_ p: [Double], _ q: [Double]) -> Double { (q[j] - p[j]) / or(q[0] - p[0], 1) }
        let S = s(b, c), m = (i > 0 ? lim(s(a, b), S) : S) * D, z = (i < n - 1 ? lim(S, s(c, e)) : S) * D, w = c[j] - b[j]
        return b[j] + u * (m + u * (3 * w - 2 * m - z + u * (m + z - 2 * w))) }
    return Reach(hC: at(1), hP: at(2), headU: at(3), headF: at(4), pit: at(5), cmp: at(6), lift: at(7), d: at(8))
}
extension Plan {
    @discardableResult func cry(_ T: Double, _ q: Ask) -> Double {
        let L: [[Double]] = q.bursts ?? q.style.flatMap { CRIES[$0] } ?? CRIES[["short", "long", "many"][Int(floor(rnd() * 3))]]!, V = or(q.v, 1) // 动作快慢不改叫声长短
        let last = voice.last { $0.a <= T }, a0 = max(T + 0.02, last.map { $0.b + GAP } ?? 0)
        voice = voice.filter { c in c.a <= T && c.b > T - 3 } // 还没出口的不叫了，正叫着的叫完再接
        for (i, l) in L.enumerated() { voice.append(Voice(id: q.id, kind: q.kinds?[i], a: a0 + l[0], b: a0 + l[0] + l[1], k: clamp(l[2] * or(q.k, 1), 0.4, 1.3))) }
        return (voice[voice.count - 1].b + 0.1 - T) * V
    }
    /// 盯着目标：list [[秒, 几成]…]。眼先到头后到。没有坐标就是看你
    @discardableResult func stareAt(_ a: Double, _ q: Ask, _ list: [[Double]], _ when: Double) -> Plan {
        let t1 = list[list.count - 1][0]
        guard let x = q.at else { return see(a + list[0][0], t1 - list[0][0] - 0.2) }
        let h = headAt(pose(a + when / (mod?.v ?? 1))), A = aimHead(x - h[0], lineOf(q.z, q.h ?? 60) - h[1], dir)
        for (n, w, early) in [(Ch.ex, A.ex, 0.08), (.ey, A.ey, 0.08), (.gx, A.gx, 0.0), (.hy, A.hy, 0.0), (.pit, A.pit, 0.0)] {
            let l = list.map { r in [max(0.03, r[0] - early), w * r[1]] + r.dropFirst(2) }
            if q.eye == true { lay(n, a, l) } else { key(n, a, l) }
        }
        return self
    }
    /// 看见够不着的飞虫：先冲它叫一声，再咔咔咔磕一阵牙，停下盯着看，再来。叠在手头的事上面；手头的事自己盯着东西的，头听它的
    @discardableResult func chatter(_ T: Double, _ q: Ask) -> Double {
        let D = clamp(or(q.hold, 4), 1, 12); var L: [(kind: String?, l: [Double])] = [], t = 0.25, i = 0
        while t < D - 0.5 {
            let n = i % 3, d = min(n != 0 ? 1.15 - 0.2 * Double(n) + 0.25 * rnd() : i % 2 != 0 ? 0.74 : 0.46, D - 0.1 - t)
            L.append((n != 0 ? "chatter" : nil, [t, d, n != 0 ? 1 : 0.75])); t += d + (n != 0 ? 0.45 + 0.3 * rnd() : 0.2); i += 1
        }
        cry(T, q.with { $0.bursts = L.map { $0.l }; $0.kinds = L.map { $0.kind } })
        if q.at != nil && !(tr.fol.end > 0 || at(.fol, T) > 0) {
            let s = q.with { $0.eye = true }, z = [[0.1, 0], [0.34, 1, out], [D - 0.1, 1], [D + 0.3, 0]]
            stareAt(T, s, z, 0)
            tail4(T, s, z, 0)
        }
        lay(.whisk, T, [[0.2, 0.8, out], [D - 0.1, 0.8], [D + 0.3, 0]])
        lay(.pup, T, [[0.2, 0.7, out], [D - 0.1, 0.7], [D + 0.3, 0]])
        lay(.tip, T, join([[0.3, 0]], L.flatMap { [[$0.l[0] + 0.1, 1.4], [$0.l[0] + $0.l[1], 0.5]] }, [[D + 0.3, 0]]))
        for n in [Ch.flatA, .flatB] { lay(n, T, [[0.2, -0.3, out], [D - 0.1, -0.3], [D + 0.3, 0]]) }
        lay(.hdx, T, [[0.1, 0], [0.4, 16, out], [D - 0.1, 16], [D + 0.3, 0]]) // 脖子往前探
        tailOut(T, 0.1, D - 0.2, 0)
        return D
    }
    /// 从这里起跟着目标走。上一次跟到一半的，见 track
    @discardableResult func tail4(_ a: Double, _ q: Ask, _ list: [[Double]], _ when: Double) -> Plan {
        guard let x = q.at else { return self } // JS 里没有目标（没指东西的 catchFly）会算出 NaN；这里就不跟
        let h = headAt(pose(a + when / (mod?.v ?? 1))), H = q.h ?? 60, c = Aimed()
        c.id = q.id; c.eye = q.eye == true; c.px = at(.x, a); c.x = x; c.up = or(q.up, 0); c.h = H; c.sy = lineOf(q.z, H); c.hx = h[0]; c.hy = h[1]; c.from = chase; c.from?.from = nil; chase = c
        return c.eye ? lay(.fol, a, list) : key(.fol, a, list)
    }
    /// 嘴凑过去并且一直跟着。over 要够的那一点比物体报的 h 低多少。上一次正跟着的，从那时的位置接着跟
    @discardableResult func sipAt(_ a: Double, _ q: Ask, _ list: [[Double]]) -> Plan {
        let H = q.h ?? 370, x = q.at ?? .nan, c = Aimed()
        c.id = q.id; c.out = q.tongue ?? 1; c.x = x; c.up = or(q.up, 0) + or(q.over, 0); c.h = H; c.sy = lineOf(q.z, H)
        if let o = sip { c.ox = o.x + o.ox - x; c.oh = o.h + o.oh - H; c.vx = o.vx; c.vh = o.vh }
        sip = c
        return key(.sip, a, list)
    }
    // 贴得比 min 还近：碎步倒退到离它 to
    @discardableResult func backOff(_ q: Ask, _ min: Double, _ to: Double) -> Plan {
        let g = goal!
        let d = dir
        guard let x0 = q.at else { return self }
        let D = d * (x0 - g.x)
        if D >= min || g.pose != "stand" || nook != nil {
            return self
        }
        let x = clamp(g.x + d * (D - to), room[0], room[1])
        let dx = d * (x - g.x)
        let n = ceil(-dx / 165)
        let T = 0.34 * n
        if n < 1 {
            return self
        }
        hops(t, dx, n).tr.x.to(t, t + T, x, .leap)
        // 和脚步同一个钟，不跟着动作快慢缩放
        goalNow()
        hopT = t + T
        // 退完之前不再叠一段跟脚
        t += T * 0.9
        lead = T * 0.9
        return self
    }
    // 排着的步子错开以后，等四只脚都落了地再开始抬爪
    @discardableResult func planted() -> Plan {
        steady(since!)
        for f in FEET {
            for s in steps[f] {
                t = max(t, s.b - 0.12)
            }
        }
        return self
    }
    // 起来之前先沉一下；本来就比那还低的，直接起
    func dip(_ n: Ch, _ s: Double, _ v: Double) -> [[Double]] { at(n, t) < v - 20 ? [] : [[s, v]] }
    // 正立着就被叫去做别的：等上身差不多落下来再开始
    @discardableResult func landed() -> Plan {
        t += 0.34 * clamp((abs(at(.hC, t) - goal!.hC) - 60) / 200)
        return self
    }
    // 身子还要多久才转正（秒）：正转着就被叫去咬，等转过来再下嘴
    @discardableResult func faced(_ a: Double) -> Double {
        var t = 0.0
        while t < 0.9 && abs(at(.yawC, a + t) - tr.yawC.end) > 0.45 {
            t += 0.03
        }
        return t
    }
    // 嘴在 when 那一刻要够到目标：差多少就把头挪多少，从 list 开头挪到结尾
    @discardableResult func bringMouth(_ a: Double, _ q: Ask, _ when: Double, _ t0: Double, _ t1: Double, _ lim: Double = 90, _ off0: Double? = nil) -> Plan {
        guard let x = q.at else { return self }
        let off = off0 ?? t1 + 0.5
        key(.aim, a, [[max(0.05, when - 0.05), 1], [t1, 1], [off, 0]])
        let p = pose(a + when / (mod?.v ?? 1))
        let m = mouthAt(p)
        let dx = clamp((x - m[0]) * dir, -lim, lim)
        let dy = clamp(m[1] - lineOf(q.z, q.h ?? 40.0), -lim, lim)
        lay(.hdx, a, [[t0, 0], [when, dx], [t1, dx], [off, 0]])
        return lay(.hdy, a, [[t0, 0], [when, dy], [t1, dy], [off, 0]])
    }
    // 舌头从 t 起往上卷着舔一下，约 0.36 秒
    @discardableResult func licks(_ a: Double, _ times: [Double], _ len: Double = 1.1) -> Plan {
        key(.tongue, a, times.flatMap { t -> [[Double]] in [[t, 0], [t + 0.1, len, out], [t + 0.24, len * 0.85], [t + 0.35, 0]] })
        return key(.lap, a, times.flatMap { t -> [[Double]] in [[t + 0.06, 0], [t + 0.24, 1], [t + 0.36, 1], [t + 0.4, 0]] })
    }
    // 后腿立起来，两只前爪扒上去：轮流往下扒拉，站不稳就倒一下脚，身子跟着晃，最后落回四只脚。
    // u 转向正面多少：目标在前方就侧着够，越靠近头顶越转过来，没有目标就是扒屏幕这边的你。q.loom 往屏幕凑近几成：往前走半步，脸和爪子大一圈，两只爪子分开趴在玻璃上
    @discardableResult func beg(_ q: Ask) -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let you = q.at == nil
        let near_ = or(q.loom, 0)
        let T = clamp(or(q.hold, 2.6), 0.6, 5)
        let R = 0.46
        let t0 = 0.56
        let t1 = t0 + T
        let B = 0.42
        let n = max(1, floor((T - 0.1) / B))
        let y0 = d < 0 ? PI - 0.3 : 0.3
        let D = you ? 0.0 : d * (q.at! - g.x)
        let u = you ? 0.86 : ease((170 - D) / 210)
        let Y = lerp(0.3, PI / 2 - 0.16, u)
        let yaw = d < 0 ? PI - Y : Y
        let H = lerp(74, 90, u)
        let L = 148 - H
        let up_ = lerp(488, 438, u)
        let near = d < 0 ? "L" : "R"
        let far = d < 0 ? "R" : "L"
        let back = clamp((D + 60) * u, -90, 60)
        let on = you ? 0.0 : max(0, d * (clamp(g.x + d * clamp(D - 300, 0, 130), room[0], room[1]) - g.x))
        let gx = g.x + d * on
        func home(_ f: Foot) -> P2 {
            return g.feet[f]! + P2(d * on, 0)
        }
        let P = [g.x - cos(y0) * 148 + d * (you ? 0 : back + on), g.z - sin(y0) * 148 + 60 * near_]
        let F = [cos(yaw), sin(yaw)]
        let S = [sin(yaw), -cos(yaw)]
        let X = P[0] + F[0] * H
        let Z = P[1] + F[1] * H
        func put(_ n: Ch, _ v0: Double, _ v: Double) {
            key(n, a, [[R, v], [t1, v], [t1 + 0.5, v0]])
        }
        key(.sip, a, [[0.1, at(.sip, a)], [R, 0, out]])
        put(.yawC, y0, yaw)
        put(.yawP, y0, yaw)
        put(.z, g.z, Z)
        put(.cmp, 0, L)
        put(.headF, 78, lerp(14, 26, u))
        put(.hdx, 0, lerp(-34, 0, u))
        put(.hdy, 0, lerp(48, 14, u))
        let sway = (0..<Int(n)).map { i in (t: t0 + Double(i) * B + B * 0.6, s: i % 2 != 0 ? 1.0 : -1.0) }
        key(.x, a, join([[R, X]], sway.map { (t, s) -> [Double] in [t, X + 9 * s] }, [[t1, X], [t1 + 0.5, gx]]))
        key(.hC, a, join(dip(.hC, 0.12, max(226, at(.hC, a) - 24)) + [[R, up_, out]], sway.enumerated().map { (i, w) -> [Double] in [w.t, up_ - (i % 2 != 0 ? 14 : 0)] }, [[t1, up_ - 8], [t1 + 0.42, 262, inn], [t1 + 0.56, 262 - (up_ - 270) / 3, STOP], [t1 + 0.9, g.hC]]))
        key(.hP, a, dip(.hP, 0.13, 218) + [[R - 0.02, lerp(262, 236, u), out], [t1, lerp(256, 230, u)], [t1 + 0.44, 250], [t1 + 0.7, g.hP]])
        key(.headU, a, [[0.12, 98], [R, 126], [t1, 124], [t1 + 0.6, 112]])
        // 半立着就不用再蹲
        // 后脚：转过去时跟着换位置；中间有一次站不稳，倒一步再站回来。近侧后脚、近侧前爪、远侧后脚、远侧前爪，依次离地
        func spot(_ f: Foot, _ s: Double = 0) -> P2 {
            let l = (f.left ? 1.0 : -1.0) * 60.0 + s
            return P2(P[0] + F[0] * 14 + S[0] * l, P[1] + F[1] * 14 + S[1] * l)
        }
        let tw = t0 + floor(n / 2) * B
        if u > 0.02 || on > 5 {
            step(Foot(near + "H"), a + 0.01, a + 0.14, spot(Foot(near + "H")), 22)
            step(Foot(far + "H"), a + 0.14, a + 0.28, spot(Foot(far + "H")), 22)
        }
        if n > 2 {
            step(Foot(near + "H"), a + tw, a + tw + 0.16, spot(Foot(near + "H"), near == "L" ? 30 : -30), 26)
            step(Foot(near + "H"), a + tw + B, a + tw + B + 0.18, spot(Foot(near + "H")), 22)
        }
        for (f, t) in [(Foot(far + "H"), 0.5), (Foot(near + "H"), 0.7)] {
            step(f, a + t1 + t, a + t1 + t + 0.18, home(f), 20)
        }
        if on > 5 {
            for f in [Foot.LF, .RF] {
                step(f, a + t0, a + t0 + 0.2, home(f), 0)
            }
        }
        // 爪子还在上面，落脚点先挪到前面
        // 前爪：侧着时都伸向目标，转过来以后左右分开，从脸两边往上够，嘴和眼睛一直看得见
        let off = you ? 0.0 : d * (q.at! - X)
        let reach = clamp(off - 60, 60, 225)
        let side = clamp(off, -60, 60) * u
        let h = q.h ?? 500.0
        let top = you ? 408 + 12 * near_ : lerp(clamp(h - 100, 320, 530), clamp(h - 110, 330, 500), u)
        let up = you ? 40 - 22 * near_ : lerp(104, 74, u)
        for (c, o) in [("n", 0.0), ("f", 1.0)] {
            frame(c, 0)
            let x0 = lerp(reach - 14 * o, (truthy(o) ? 138 : -130) * (1 + 0.3 * near_), u) + side
            let w = 0.22 * o
            let y0 = top - lerp(34, 18, u) * o
            let held = at(Ch(c + "0"), a) > 0.3
            func from(_ p: [Double]) -> [[Double]] {
                return held ? [] : [p]
            }
            var x: [[Double]] = (from([0.02 + w, 80]) + [[R - 0.04 + w / 3 - 0.1 * near_, x0 * (0.8 + 0.25 * near_)], [t0, x0, inn]])
            var y: [[Double]] = (from([0.02 + w, 60]) + [[R - 0.06 + w / 3 + 0.06 * near_, y0 + 30 - 30 * near_, truthy(near_) ?  EASE : out], [t0, y0, inn]])
            var r: [[Double]] = (from([0.26, 40]) + [[R, 88]])
            // 爪子还举着：从原处接着够
            for i in stride(from: 0, to: Int(n), by: 1) {
                let t = t0 + Double(i) * B
                if Double(i % 2) == o {
                    x.append([t + B * 0.7, x0 * 0.88])
                    y.append([t + B * 0.12, y0 + 12]); y.append([t + B * 0.7, y0 - 80, inn])
                    r.append([t + B * 0.7, 62])
                } else {
                    x.append([t + B * 0.45, x0 * 1.06]); x.append([t + B * 0.8, x0])
                    y.append([t + B * 0.45, y0 + up, out]); y.append([t + B * 0.8, y0, inn])
                    r.append([t + B * 0.5, 96]); r.append([t + B * 0.8, 84])
                }
            }
            key(Ch(c + "0"), a, join(from([0.08 + w, 0]), [[held ? 0.2 : 0.34 + w * 0.8, 1], [t1 + 0.08 + 0.06 * o, 1], [t1 + 0.42 + 0.06 * o, 0]]))
            key(Ch(c + "x"), a, join(x, [[t1 + 0.4, 90]]))
            key(Ch(c + "y"), a, join(y, [[t1 + 0.16, 290], [t1 + 0.34, 90], [t1 + 0.44, 42, inn]]))
            key(Ch(c + "r"), a, join(r, [[t1 + 0.18, 50], [t1 + 0.4, 0]]))
        }
        key(.pad, a, [[0.3, 0], [R, 1], [t1, 1], [t1 + 0.2, 0]])
        key(.roll, a, join([[0.4, 0]], sway.map { (t, s) -> [Double] in [t, 7 * s] }, [[t1 + 0.3, 0]]))
        key(.sad, a, [[0.3, 0.3], [t1, 0.3], [t1 + 0.5, 0]])
        key(.whisk, a, [[0.3, 0.8], [t1, 0.7], [t1 + 0.5, 0]])
        key(.pup, a, [[0.3, 0.8], [t1, 0.8], [t1 + 0.5, 0]])
        ears(a, [[0.1, 0.3, out], [0.34, -0.3], [t1, -0.25], [t1 + 0.5, 0]])
        key(.tail, a, [[0.4, 0.8], [t1, 0.8], [t1 + 0.7, 1]])
        key(.lash, a, [[0.5, 0], [0.8, 0.35 + 0.5 * near_], [t1, 0.35 + 0.5 * near_], [t1 + 0.4, 0]])
        key(.loom, a, [[0.12, 0], [t0, near_, out], [t1, near_], [t1 + 0.5, 0]])
        stareAt(a, q, [[0.08, 0], [0.36, 1], [t1 + 0.3, 1], [t1 + 0.7, 0]], t0 + 0.1)
        if !(you) {
            tail4(a, q, [[0.2, 0], [t0, 1], [t1, 1], [t1 + 0.4, 0]], t0 + 0.1)
        }
        done("立起来扒", a, t1 + 0.9)
        if on > 5 {
            goalNow()
        }
        return self
    }
    // 蹿起来抱：蹲一下，后腿蹬直，上身竖着腾空，两只前爪张开，到最高处往中间一合；抱没抱着都往下落，脚一沾地又抬头盯着。没有目标就朝你扑。
    // up 离地到最高点几秒，R 最高处胸离跳起来的脚底多高，X 那时胸在哪
    @discardableResult func spring(_ q: Ask) -> Plan {
        var a = t
        let d = dir
        let V = (mod?.v ?? 1)
        let k = tr
        let mod = mod
        self.mod = Mod()
        let sat = goal.pose == "sit"
        let near = q.at.map { d * ($0 - goal.x) < 300 } ?? false
        if goal.pose != "stand" {
            go("stand", 0.42)
            if !(near) {
                t = a
            }
            tr.blink.hold(a)
            tr.blink.to(a, a + 0.08, 0)
        }
        // 盯着，不眨眼
        // 坐着的：站起来的那一下就是蹲下去蓄力
        if near {
            backOff(q, 300, 390).planted()
        }
        // 太近：抱的时候爪子会挡着脸，先退开
        a = t
        let g = goal!
        let h = q.h ?? 540.0
        let at = q.at ?? g.x + d * 400
        let R = clamp(h - 130, 262, 450)
        let A = arc(deck.y, clamp(h + 24 - R, 105, 300))
        let C = coiled(a) ? 0.1 : max(0.22, 0.3 / V) // 蓄足了的，直接蹬
        let b = a + C
        let off = b + 0.17
        let on = off + A.T
        let top = off + A.up
        let x0 = g.x - d * 26
        let p0 = sat ? 208.0 : 172.0
        let H = 148 * sqrt(1 - sq(((R - 250) / 296)))
        let v = clamp((d * (at - x0) - 212 - H * C3) / (A.up + 0.085), 0, 560)
        let X1 = clamp(x0 + d * v * (A.T + 0.085), room[0], room[1])
        let W = (X1 - x0) / (A.T + 0.085)
        let x1 = clamp(X1 + W * 0.06, room[0], room[1])
        // 抱在下巴前面、胸口高：两条手臂平着伸，不横在脸上
        // 坐着起来的，屁股已经贴着地，不再往下压
        for n in [Ch.hC, .hP, .headU, .headF, .cmp, .x, .tail, .n0, .f0] {
            _ = k[n].yielding(a, [[1, 0]])
        }
        k.hC.to(a, b - 0.02, 178)
        k.hP.to(a, b, p0)
        k.x.to(a, b, x0).to(b, off, x0 + W * 0.085, inn).to(off, on, X1, .lin).to(on, on + 0.16, x1, out)
        k.headU.to(a, b, 104).to(b, off + 0.06, 150).to(on - 0.1, on + 0.1, 96).to(on + 0.14, on + 0.5, 116)
        k.headF.to(a, b, 84).to(b, top, 40).to(top + 0.06, on, 74)
        k.cmp.to(a, b, 0).to(b, off + 0.12, 148 - H).to(top + 0.04, on - 0.02, 0)
        launch(off, A, deck.y, [178, R], [p0, 250])
        k.hC.to(off - 0.05, top, R).to(top + 0.03, on - 0.05, 232)
        k.hP.to(off + 0.07, on + 0.07, 246)
        lock(b + 0.04, on + 0.16, "airborne", 0.14)
        fling(b, off, on, { f in self.home(f, on + 3) }, [[80, -120, 96, -150], [-52, -196, 26, -150]], nil)
        touch(on - 0.05, on + 0.07, A.v1, [232, 70, g.hC], [246, 64, g.hP])
        k.tail.to(a, b, 0.5).to(b, off + 0.16, 1.5).to(on, on + 0.4, 1.4).to(on + 0.7, on + 1.1, 1)
        // 前爪：一只从下、一只从上，张开着上去，到最高处合拢，抱着往下带一点再松
        func S(_ t: Double) -> Double {
            return d * (at - self.pose(t).chest[0])
        }
        func z(_ t: Double) -> Double {
            return t - a
        }
        let u = [b + 0.1, top - 0.08, top, top + 0.05, on - 0.04]
        for (c, x, y, o) in [("n", -18.0, -84.0, 0.0), ("f", 14.0, -14.0, 1.0)] {
            frame(c, 0)
            let X = [S(u[1]), S(u[2]), S(u[3])]
            let e = y / 3.4
            key(Ch(c + "0"), a, [[C - 0.04, 0], [C + 0.18, 1], [z(u[3]), 1], [z(u[4]), 0]])
            key(Ch(c + "x"), a, [[C, 84], [C + 0.15, 150 + 22 * o], [z(u[1]), X[0] + x], [z(u[2]), X[1] + (truthy(o) ? 12 : -14), inn], [z(u[3]), X[2] - 18], [z(u[4]), 110]])
            key(Ch(c + "y"), a, [[C, 60], [C + 0.13, 170 + 50 * o], [z(u[1]), h + y], [z(u[2]), h + e, inn], [z(u[3]), h + e - 20], [z(u[4]), 90]])
            key(Ch(c + "r"), a, [[C, 10], [z(u[1]), truthy(o) ? 20 : 84, out], [z(u[2]), truthy(o) ? 52 : 78], [z(u[4]), 0]])
        }
        key(.pad, a, [[C, 0], [z(top) - 0.1, 1], [z(top) + 0.1, 1], [z(on), 0]])
        key(.pup, a, [[0.12, 0.9], [z(on), 1], [z(on) + 0.6, 0]])
        key(.whisk, a, [[0.15, 0.9], [z(on) + 0.3, 0.7], [z(on) + 0.7, 0]])
        key(.roll, a, [[C, 0], [z(top), -7], [z(on), 0]])
        ears(a, [[0.12, -0.3, out], [z(top), -0.2], [z(on), 0.5], [z(on) + 0.25, -0.3], [z(on) + 0.8, 0]])
        key(.hdy, a, [[C, 0], [z(off) + 0.06, 40], [z(top) + 0.06, 40], [z(on), -6], [z(on) + 0.5, 0]])
        key(.wig, a, [[0.06, 0], [0.12, 1], [C - 0.06, 1], [C, 0]])
        stareAt(a, q, [[0.08, 0], [0.24, 1], [z(on), 1]], z(top))
        goalNow()
        bites = [Bite(id: q.id, part: "paw", t: top + 0.01)]
        st("蹿起来抱", a, on + 0.1)
        if q.peep == true {
            tail4(a, q, [[C, 0], [z(u[2]), 1], [z(on) - 0.02, 0]], z(top))
            t = on + 0.18
            self.mod = mod
            return peep()
        }
        stareAt(on, q, [[0.02, 1], [0.2, 1, out], [0.95, 1], [1.25, 0]], 0.4)
        st("又抬头盯着", on + 0.1, on + 1)
        t = on + 1
        self.mod = mod
        return self
    }
    // 扑飞虫：后腿站直，近侧爪从上、远侧爪从下，往中间一合。够不着的蹿起来合（spring）。合完都低头张开爪子看看有没有
    @discardableResult func clap(_ q: Ask) -> Plan {
        let h = q.h ?? 460.0
        if h > 560 {
            return spring(q.with { $0.peep = true })
        }
        backOff(q, 230, 300).planted()
        let a = t
        let d = dir
        let g = goal!
        let V = (mod?.v ?? 1)
        let u = clamp((h - 320) / 200)
        let at = q.at ?? g.x + d * 300
        let R = 0.44
        let C = 0.64
        let H = 0.8
        lean(a, [[0.13, 0], [R, lerp(-50, -104, u), out], [H, lerp(-50, -104, u)]])
        key(.x, a, [[0.13, g.x], [R, g.x + d * lerp(8, -16, u), out], [C, g.x + d * lerp(22, -4, u)], [H, g.x + d * lerp(6, -22, u)]])
        key(.hC, a, dip(.hC, 0.13, max(222, self.at(.hC, a) - 24)) + [[R, lerp(340, 456, u), out], [C, lerp(350, 470, u)], [H, lerp(336, 440, u)]])
        key(.hP, a, dip(.hP, 0.13, 214) + [[R, lerp(246, 268, u), out], [H, 250]])
        key(.headU, a, [[0.13, 100], [R, 120], [H, 118]])
        key(.headF, a, [[R, -28], [H, -20]])
        key(.tail, a, [[0.3, 0.7], [H, 0.8]])
        // 已经立着就不用再蹲
        func S(_ t: Double) -> Double {
            return d * (at - self.pose(a + t / V).chest[0])
        }
        let X = [S(R), S(C)]
        for (c, x0, y0, x1, y1) in [("n", -30.0, 30.0, -8.0, -18.0), ("f", -30.0, -122.0, 8.0, -54.0)] {
            frame(c, 0)
            key(Ch(c + "0"), a, [[0.1, 0], [0.28, 1], [H, 1]])
            key(Ch(c + "x"), a, [[0.06, 84], [R, X[0] + x0, out], [C - 0.1, X[1] + x0], [C, X[1] + x1, inn], [H, X[1] + x1 - 16]])
            key(Ch(c + "y"), a, [[0.06, 60], [R, h + y0, out], [C - 0.1, h + y0], [C, h + y1, inn], [H, h + y1 - 26]])
            key(Ch(c + "r"), a, [[0.1, 20], [R, c == "f" ? 84 : 30], [C, c == "f" ? 74 : 58], [H, 66]])
        }
        key(.pad, a, [[0.2, 0], [R, 1], [H, 1]])
        key(.pup, a, [[0.12, 0.9], [H, 1]])
        key(.whisk, a, [[0.15, 0.9], [H, 0.8]])
        ears(a, [[0.12, -0.3, out], [H, -0.25]])
        stareAt(a, q, [[0.08, 0], [0.3, 1], [H, 1]], C)
        tail4(a, q, [[0.1, 0], [R, 1], [C + 0.02, 1], [H + 0.2, 0]], C)
        bites = [Bite(id: q.id, part: "paw", t: a + (C + 0.02) / V)]
        t = a + H / V; st("两爪一合", a, t)
        return peep()
    }
    // 半立着，把合着的爪子收到胸前，低头，张开爪子看看里面有没有，再落回四只脚
    @discardableResult func peep() -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let T = 1.16
        let E = 1.74
        let hC = 372.0
        lean(a, [[0.34, -76], [T, -76], [E - 0.12, 0]])
        key(.hC, a, [[0.34, hC], [T, hC - 6], [E - 0.16, 244, inn], [E + 0.1, g.hC]])
        key(.hP, a, [[0.34, 224], [T, 222], [E, g.hP]])
        key(.headU, a, [[0.34, 104], [T, 102], [E, g.headU]])
        key(.headF, a, [[0.34, 4], [T, 4], [E, g.headF]])
        for (c, x, y, o) in [("n", 128.0, -150.0, -24.0), ("f", 150.0, -128.0, 30.0)] {
            if at(Ch(c + "0"), a) < 0.3 {
                frame(c, 0)
            }
            key(Ch(c + "0"), a, [[0.24, 1], [T, 1], [E - 0.1, 0]])
            key(Ch(c + "x"), a, [[0.34, x + 8], [0.5, x + 8], [0.66, x + 8 + o, out], [T, x + 8 + o], [E - 0.12, 90]])
            key(Ch(c + "y"), a, [[0.34, hC + y], [0.5, hC + y], [0.66, hC + y - 14, out], [T, hC + y - 14], [E - 0.1, 42, inn]])
            key(Ch(c + "r"), a, [[0.34, 60], [0.5, 60], [0.66, 84, out], [T, 84], [E - 0.1, 0]])
        }
        key(.pad, a, [[0.3, 0.4], [0.5, 0.4], [0.66, 1], [T, 1], [E - 0.2, 0]])
        key(.hdy, a, [[0.12, 0], [0.4, -26], [T, -26], [E, 0]])
        key(.pit, a, [[0.1, 0], [0.4, 0.36], [T, 0.36], [T + 0.3, 0]])
        key(.gx, a, [[0.36, d * 4], [T, d * 4], [E, 0]])
        key(.hy, a, [[0.36, 0]])
        key(.ey, a, [[0.08, 12, out], [T, 12], [T + 0.1, 0]])
        key(.ex, a, [[0.08, d * 3, out], [0.68, d * 3], [0.76, -d * 5], [0.94, -d * 5], [1.02, d * 7], [T, d * 7], [T + 0.1, 0]])
        key(.roll, a, [[0.6, 0], [0.84, 8], [T, 8], [E, 0]])
        key(.pup, a, [[0.5, 0.5], [T, 0.3], [E, 0]])
        key(.whisk, a, [[0.5, 0.4], [E, 0]])
        ears(a, [[0.4, -0.2], [T, 0.1], [E, 0]])
        key(.tail, a, [[0.4, 0.8], [T, 0.8], [E + 0.1, 1]])
        key(.wig, a, [[0.05, 0]])
        return done("张开爪子看看", a, E + 0.1)
    }
    // 急得坐不住：前爪来回踩，尾巴竖着抖，坐下还没坐稳又站起来，一直盯着
    @discardableResult func antsy(_ q: Ask) -> Plan {
        landed()
        let a = t
        let mod = mod
        let V = (mod?.v ?? 1)
        let n = clamp(jsRound((or(q.hold, 3.6)) / 1.9), 1, 5)
        let N = dir < 0 ? "L" : "R"
        let F = N == "L" ? "R" : "L"
        var tip: [(s: Double, e: Double)] = []
        self.mod = Mod()
        func patter(_ m: Double) {
            let s = t
            let B = 0.16 / V
            let g = goal!
            var hC: [[Double]] = []
            var roll: [[Double]] = []
            let y = [[0.12, 1.6]]
            for i in stride(from: 0, to: Int(m), by: 1) {
                let f = i % 2 != 0 ? F : N
                let t = Double(i) * B
                step(Foot(f + "F"), s + t + 0.01, s + t + B * 0.95, g.feet[Foot(f + "F")]!, 40)
                hC.append([t + B * 0.5, g.hC + 7]); hC.append([t + B, g.hC - 9])
                roll.append([t + B * 0.6, i % 2 != 0 ? 5 : -5])
            }
            let T = m * B
            key(.hC, s, join(hC, [[T + 0.12, g.hC]]))
            key(.roll, s, join(roll, [[T + 0.14, 0]]))
            key(.tail, s, join(y, [[T, 1.6]]))
            tip.append((s, s + T))
            t = s + T
        }
        for i in stride(from: 0, to: Int(n), by: 1) {
            patter(i > 0 ? 4 : 5)
            go("sit", 0.5 / V)
            go("stand", 0.46 / V)
        }
        patter(4)
        let T = t - a
        key(.tail, t, [[0.4, 1]])
        key(.tip, a, join(tip.flatMap { (s, e) -> [[Double]] in [[s - a + 0.1, 1], [e - a, 0.9]] }, [[T + 0.3, 0]]))
        ears(a, [[0.14, -0.3, out], [T, -0.25], [T + 0.3, 0]])
        key(.pup, a, [[0.2, 0.85], [T, 0.8], [T + 0.3, 0]])
        key(.whisk, a, [[0.2, 0.7], [T, 0.6], [T + 0.3, 0]])
        key(.sad, a, [[0.3, 0.22], [T, 0.22], [T + 0.3, 0]])
        stareAt(a, q, [[0.08, 0], [0.3, 1], [T, 1], [T + 0.3, 0]], 0.3)
        self.mod = mod
        t = a + T + 0.3
        st("急得坐不住", a, t)
        return self
    }
    // 四只脚从 a 起小步倒着退（或往前挪）dx，对角两只一起，分 n 趟
    @discardableResult func hops(_ a: Double, _ dx: Double, _ n: Double, _ dz: Double = 0) -> Plan {
        let d = dir
        let g = goal!
        let N = d < 0 ? "L" : "R"
        let F = d < 0 ? "R" : "L"
        for i in stride(from: 0, to: Int(n * 2), by: 1) {
            for k in i % 2 != 0 ? [Foot(F + "H"), Foot(N + "F")] : [Foot(N + "H"), Foot(F + "F")] {
                step(k, a + 0.02 + 0.17 * Double(i), a + 0.18 + 0.17 * Double(i), g.feet[k]! + P2(d * dx, dz) * ((floor(Double(i) / 2) + 1) / n), 16)
            }
        }
        return self
    }
    // 伸一只前爪去够、去拨面前的东西。后脚不动，身子斜着往前靠；q.lip { h 比脚下高多少, x0, x1 } 面前有道沿，就把近侧前爪实实搭在沿上撑着，远侧那只先试探一下，再平着往外一拨。
    // 没有沿就四脚站着只抬一只，够几下。lip 沿高，D 目标离胸多远
    @discardableResult func pawOver(_ q: Ask) -> Plan {
        backOff(q, 265, 405).planted()
        // 贴得太近：先倒退。脚落稳了再抬爪
        let a = t
        let d = dir
        let g = goal!
        let s = q.lip
        let on = s != nil
        let lip = s?.h ?? 0
        let D0 = q.at == nil ? 405.0 : d * (q.at! - g.x)
        let want = D0 > 460 ? D0 - 408 : D0 < 370 ? D0 - 400 : 0.0
        let gx = truthy(want) ? clamp(g.x + d * want, room[0], room[1]) : g.x
        let go = abs(gx - g.x) > 12 ? d * (gx - g.x) : 0.0
        let D = D0 - go
        let h = on ? lip + 22 : clamp(q.h ?? 340.0, 90, 430)
        let n = clamp(floor(or(q.times, (on ? 1 : (or(q.hold, 1.7)) / 0.56))), 1, 9)
        let t0 = on ? 0.5 : 0.3
        let B = on ? 0.74 : 0.56
        let t1 = t0 + n * B
        let E = t1 + 0.55
        let hC = on ? clamp(lip + 34, 300, 410) : g.hC + 26 * clamp((h - 220) / 160)
        let up = max(0, hC - g.hC)
        let L = 54 * pow((up / 170), 1.6)
        let X = g.x + d * (go + clamp(D - 396, -24, 64) - L * C3)
        func hold(_ c: Ch, _ v: Double) {
            key(c, a, [[t0 - 0.06, v, out], [t1, v], [E, g[c]]])
        }
        let tx = d * ((q.at ?? gx + d * 405) - X) - CHEST
        let P = on ? clamp(tx - 118, 60, 160) : 0.0
        let sx = on ? clamp(P, max(60, d * ((d > 0 ? s!.x0 : s!.x1) - X) - CHEST + 34), 205) : 0.0
        if on {
            key(.hC, a, [[0.1, g.hC - 16, out], [t0 - 0.06, hC + 10, out], [t0 + 0.12, hC], [t1, hC], [E - 0.1, g.hC - 14, inn], [E + 0.14, g.hC]])
        } else {
            hold(.hC, hC)
        }
        hold(.hP, g.hP - (on ? 16 : 0))
        hold(.headU, on ? 148 : g.headU + 26)
        hold(.headF, on ? 40 : g.headF - 24)
        key(.cmp, a, [[t0 - 0.06, g.cmp + L, out], [t1, g.cmp + L], [E, g.cmp]])
        hold(.tail, 1.25)
        func hit(_ i: Double) -> Double {
            return t0 + i * B + B * 0.66
        }
        let kick = (0..<Int(n)).map { i in hit(Double(i)) }
        key(.x, a, join([[t0 - 0.06, X, out]], kick.flatMap { t -> [[Double]] in [[t - 0.1, X - d * 6], [t + 0.06, X + d * 12, out]] }, [[t1, X], [E, gx]]))
        if truthy(go) {
            let N = d < 0 ? "L" : "R"
            let F = d < 0 ? "R" : "L"
            func to(_ k: Foot) -> P2 {
                return g.feet[k]! + P2(d * go, 0)
            }
            step(Foot(N + "H"), a + 0.02, a + 0.19, to(Foot(N + "H")), 22)
            step(Foot(F + "H"), a + 0.2, a + 0.37, to(Foot(F + "H")), 22)
            step(Foot(N + "F"), a + (on ? t0 : 0.08), a + (on ? t0 + 0.2 : 0.25), to(Foot(N + "F")), on ? 0 : 20)
            step(Foot(F + "F"), a + (on ? t0 : 0.24), a + (on ? t0 + 0.2 : 0.4), to(Foot(F + "F")), on ? 0 : 20)
        }
        if on {
            let y = lip + 50
            frame("n", 0)
            key(.n0, a, [[0.06, 0], [0.26, 1], [t1 + 0.06, 1], [t1 + 0.44, 0]])
            key(.nx, a, [[0.02, 80], [0.32, sx - 12, out], [t0 - 0.08, sx, inn], [t1 + 0.06, sx], [t1 + 0.4, 90]])
            key(.ny, a, [[0.02, 60], [0.32, y + 46, out], [t0 - 0.08, y, inn], [t1 + 0.06, y], [t1 + 0.2, y + 18], [t1 + 0.44, 42, inn]])
            key(.nr, a, [[0.3, 22], [t0 - 0.08, -6, inn], [t1, -6], [t1 + 0.4, 0]])
        }
        let w = on ? 0.0 : -105.0
        var x: [[Double]] = [[0.06, 80], [t0, tx - 78, out]]
        var y: [[Double]] = [[0.06, 60], [t0, h + 66 + w, out]]
        var r: [[Double]] = [[t0, 40]]
        for (i, t) in kick.enumerated() {
            let z = t0 + Double(i) * B
            // 悬着试一下 → 落到它里侧 → 平着拨出去
            x.append([z + B * 0.3, tx - 40]); x.append([t - 0.1, tx - 62]); x.append([t, tx - 26, inn]); x.append([t + 0.09, tx + 34, out]); x.append([z + B, tx - 60])
            y.append([z + B * 0.22, h + 48 + w]); y.append([z + B * 0.36, h + 62 + w]); y.append([t - 0.08, h + 30, inn]); y.append([t + 0.06, h + 30]); y.append([z + B, h + 60 + w])
            r.append([z + B * 0.3, 6]); r.append([t - 0.1, 18]); r.append([t + 0.08, -16, out]); r.append([z + B, 34])
        }
        frame("f", 0)
        key(.f0, a, [[0.12, 0], [t0 - 0.08, 1], [t1 + 0.02, 1], [t1 + 0.36, 0]])
        key(.fx, a, join(x, [[t1 + 0.36, 90]]))
        key(.fy, a, join(y, [[t1 + 0.36, 46]]))
        key(.fr, a, join(r, [[t1 + 0.36, 0]]))
        stareAt(a, q.with { $0.h = h; if on { $0.z = nil } }, [[0.08, 0], [0.34, 1, out], [t1, 1], [t1 + 0.4, 0]], t0 + 0.1)
        key(.pup, a, [[0.2, 0.9], [t1, 0.8], [E, 0]])
        key(.whisk, a, [[0.3, 0.9], [t1, 0.7], [E, 0]])
        key(.roll, a, join([[t0, -4]], kick.flatMap { t -> [[Double]] in [[t - 0.1, -6], [t + 0.08, 6, out]] }, [[E, 0]]))
        ears(a, [[0.2, -0.3, out], [t1, -0.2], [E, 0]])
        key(.tip, a, [[0.3, 0], [0.5, 0.8], [t1, 0.8], [E, 0]])
        // 沿高里已经算了纵深
        bites = kick.map { t in (Bite(id: q.id, part: "paw", t: a + (t - 0.02) / (mod?.v ?? 1))) }
        done(on ? "搭着沿拨" : "抬爪够", a, E + 0.16)
        if truthy(go) {
            goalNow()
        }
        return self
    }
    // 后脚站在原地，两只前爪一前一后搭上那道沿，身子斜着拉长：先探头往里看，再抬头看你，推一把落回来。q.lip 哪道沿，q.at 搭在哪
    @discardableResult func propped(_ q: Ask) -> Plan {
        planted()
        let a = t, d = dir, g = goal!, s = q.lip!, T = clamp(or(q.hold, 3.4), 2, 8), m = 1 + (T - 1) * 0.42 // m：什么时候从里面抬起头来
        let D = d * (q.at! - g.x), go = clamp(D - 270, -60, 150), top = clamp(s.h + 146, 306, 580), up = top - g.hC, L = 54 * pow(up / 170, 1.6)
        let X = g.x + d * (go + 14 - L * C3), y = s.h + 50
        // 身子：往后坐一下，后腿一蹬立上去；探头时胸压低，抬头时撑起来；最后推一把，前脚先着地
        key(.hC, a, [[0.2, g.hC - 24, out], [0.6, top + 12, out], [0.8, top], [1.15, top + 6], [m - 0.1, top + 5], [m + 0.45, top + 12], [T - 0.1, top + 8], [T + 0.08, top + 16, out], [T + 0.5, g.hC - 26, inn], [T + 0.68, g.hC + 6], [T + 0.95, g.hC]])
        key(.hP, a, [[0.2, g.hP - 26, out], [0.58, g.hP + 10, out], [0.85, g.hP], [m, g.hP + 4], [m + 0.5, g.hP - 6], [T, g.hP - 6], [T + 0.14, g.hP - 18], [T + 0.55, g.hP + 4], [T + 0.9, g.hP]])
        key(.cmp, a, [[0.2, g.cmp + 10], [0.6, g.cmp + L, out], [T, g.cmp + L], [T + 0.5, g.cmp]])
        key(.x, a, [[0.2, g.x - d * 16, out], [0.6, X, out], [1.15, X + d * 26], [m - 0.1, X + d * 30], [m + 0.45, X - d * 6], [T, X - d * 6], [T + 0.12, X - d * 14], [T + 0.55, g.x - d * 8], [T + 0.9, g.x]])
        // 头：探下去、左右嗅一嗅，再抬起来看你
        key(.headU, a, [[0.2, 96], [0.6, 134], [1.15, 178], [m - 0.1, 174], [m + 0.4, 144, out], [T, 134], [T + 0.6, g.headU]])
        key(.headF, a, [[0.6, 66], [1.15, 82], [m - 0.1, 86], [m + 0.4, 50, out], [T, 52], [T + 0.6, g.headF]])
        key(.pit, a, [[0.6, 0], [1.1, 0.18], [m - 0.1, 0.18], [m + 0.35, -0.08], [T, -0.05], [T + 0.4, 0]])
        key(.ey, a, [[0.08, -6, out], [0.6, 0], [0.9, 10], [m - 0.12, 10], [m + 0.02, 0, out]])
        key(.ex, a, [[0.08, d * 8, out], [0.9, d * 9], [1.6, d * 4], [m - 0.12, d * 9], [m + 0.02, 0, out]])
        key(.roll, a, [[0.35, -5], [0.62, 3], [1.2, 5], [m - 0.1, -4], [m + 0.4, 6], [T, 4], [T + 0.5, 0]])
        key(.nose, a, [[1.2, 0], [1.3, 1], [m - 0.3, 1], [m - 0.1, 0]])
        see(a + m, T - m)
        key(.pup, a, [[0.3, 0.6], [m, 0.8], [m + 0.6, 0.3], [T + 0.4, 0]])
        key(.tail, a, [[0.6, 0.7], [m, 0.8], [m + 0.5, 1.2], [T + 0.7, 1]]).key(.tip, a, [[0.8, 0], [1.2, 0.7], [T - 0.2, 0.5], [T, 0]])
        ears(a, [[0.2, -0.2, out], [1, -0.3], [m, -0.1], [T, 0]])
        // 后脚：离得远就跟上半步，抬头时倒一下重心
        let N = d < 0 ? "L" : "R", F = d < 0 ? "R" : "L"
        func at(_ k: Foot, _ x: Double) -> P2 { g.feet[k]! + P2(d * x, 0) }
        step(Foot(N + "H"), a + 0.24, a + 0.42, at(Foot(N + "H"), go - 14), 20)
        step(Foot(F + "H"), a + 0.44, a + 0.62, at(Foot(F + "H"), go + 34), 20)
        step(Foot(N + "H"), a + m + 0.2, a + m + 0.4, at(Foot(N + "H"), go - 30), 16)
        step(Foot(F + "H"), a + T + 0.5, a + T + 0.66, at(Foot(F + "H"), 0), 18)
        step(Foot(N + "H"), a + T + 0.68, a + T + 0.85, at(Foot(N + "H"), 0), 18)
        // 爪子钉在沿上：按胸口此刻在哪往回算
        for (c, o) in [("n", 0.0), ("f", 1.0)] {
            let P = clamp(q.at!, s.x0 + 24, s.x1 - 24) + d * 34 * o, b = 0.12 * o, on = 0.72 + b, off = T + 0.02 + 0.06 * o
            func X(_ t: Double) -> Double { d * (P - pose(a + t).chest[0]) }
            var x = [[0.14 + b, 80], [on - 0.2, X(on) - 40], [on - 0.07, X(on) - 8]], h = [[0.14 + b, 46], [on - 0.2, y - 74], [on - 0.07, y + 16, out], [on, y + 4 * o, inn]]; var t = on
            while t <= off { x.append([t, X(t), lin]); t += 0.05 }
            x += [[off + 0.06, X(off) - 6], [off + 0.36, 84]]; h += [[off, y + 4 * o], [off + 0.05, y + 8, out], [off + 0.2, y * 0.5], [off + 0.36, 46]]
            frame(c, 0)
            key(Ch(c + "0"), a, [[0.12 + b, 0], [0.34 + b, 1], [off + 0.1, 1], [off + 0.42, 0]]).key(Ch(c + "x"), a, x).key(Ch(c + "y"), a, h)
            key(Ch(c + "r"), a, [[0.14 + b, 0], [on - 0.12, 34], [on, -6, inn], [off, -6], [off + 0.12, 14], [off + 0.38, 0]])
        }
        return done("搭着沿站着看", a, T + 1.1)
    }
    // 舔人手里拿着挤的东西：嘴凑在管口，舌头快快地往外卷，眼睛半眯；四下一组，停一下咂咂嘴，再急着凑上去。身子高低、跟着挪，都由 sip 管，这里只排节奏和表情
    @discardableResult func lickTreat(_ q: Ask) -> Plan {
        backOff(q, 150, 230).planted()
        let a = t
        let d = dir
        let g = goal!
        let n = clamp(floor(or(q.times, (truthy(q.hold) ? q.hold! / 0.43 : 9))), 1, 24)
        let L = 0.3
        let gap = 0.54
        let t0 = 0.46
        let at = (0..<Int(n)).map { i in t0 + Double(i) * L + floor(Double(i) / 4) * gap }
        let t1 = at[Int(n - 1)] + L
        let rests = at.enumerated().filter { i, _ in i != 0 && i % 4 == 0 }.map { $0.element - gap }
        sipAt(a, q.with { $0.at = q.at ?? g.x + d * 296 }, [[t0, 1], [t1 + 0.05, 1], [t1 + 0.6, 0]])
        for c in ["n", "f"] {
            frame(c, 0)
        }
        key(.gx, a, [[0.3, d * 6], [t1, d * 6], [t1 + 0.35, 0]])
        key(.ex, a, [[0.07, d * 11, out], [t1, d * 11], [t1 + 0.1, 0]])
        key(.ey, a, [[0.07, -3, out], [t0, 7], [t1, 7], [t1 + 0.1, 0]])
        key(.whisk, a, [[0.3, 0.8], [t1, 0.7], [t1 + 0.5, 0]])
        let shut = join([[t0 + 0.2, 0], [t0 + 0.5, 1]], rests.flatMap { t -> [[Double]] in [[t, 1], [t + 0.2, 0], [t + gap, 0], [t + gap + 0.26, 1]] }, [[t1, 1], [t1 + 0.3, 0]]) // 舔着就舒服得闭上眼，停下来睁一条缝看看管口
        key(.blink, a, shut)
        key(.happy, a, shut.map { [$0[0], $0[1] * 0.5] })
        key(.squint, a, [[0.3, 0.1], [t0 + 0.2, 0.5], [t1, 0.5], [t1 + 0.4, 0]])
        key(.pit, a, join([[0.36, 0]], at.flatMap { t -> [[Double]] in [[t + 0.1, 0.07], [t + 0.26, -0.08]] }, [[t1 + 0.4, 0]]))
        key(.roll, a, join([[0.3, 0]], at.enumerated().map { (i, t) -> [Double] in [t + 0.2, i % 8 < 4 ? 5 : -3] }, [[t1 + 0.4, 0]]))
        ears(a, [[0.24, -0.3], [t0 + 0.5, 0.22], [t1, 0.2], [t1 + 0.5, 0]])
        key(.tip, a, [[0.4, 0], [0.7, 0.9], [t1, 0.9], [t1 + 0.4, 0]])
        if g.pose == "stand" {
            key(.tail, a, [[0.5, 1.4], [t1, 1.4], [t1 + 0.6, 1]])
        } else {
            key(.tailF, a, [[0.4, 1], [t1, 1], [t1 + 0.7, 0]])
        }
        let laps: [[Double]] = byTime(join(at.map { t -> [Double] in [t, 1, 0.28, -1] }, rests.map { t -> [Double] in [t + 0.2, 0.7, 0.3, 1] }, [[t1 + 0.5, 0.8, 0.36, 1], [t1 + 0.92, 0.8, 0.36, 1]]))
        lapping(a, laps, t1 + 1.4)
        key(.yawn, a, rests.flatMap { t -> [[Double]] in [[t + 0.02, 0], [t + 0.1, 0.2], [t + 0.18, 0], [t + gap - 0.1, 0], [t + gap - 0.02, 0.14], [t + gap + 0.06, 0]] })
        lay(.hdx, a, join([[t0, 0]], byTime(at.flatMap { t -> [[Double]] in [[t + 0.1, 9], [t + 0.27, -3]] } + rests.flatMap { t -> [[Double]] in [[t + 0.16, -20], [t + gap - 0.14, -22], [t + gap, 12, out]] }), [[t1 + 0.1, 0]]))
        lay(.hdy, a, join([[t0, 0]], at.flatMap { t -> [[Double]] in [[t + 0.1, -7], [t + 0.27, 8]] }, [[t1 + 0.1, 0]]))
        bites = at.map { t in (Bite(id: q.id, t: a + (t + 0.12) / (mod?.v ?? 1), out: 1)) }
        see(a + (t1 + 0.45) / (mod?.v ?? 1), 0.9)
        return done("舔", a, t1 + 1.5)
    }
    // 一下一下舔：laps [[秒, 伸多长, 多久, -1 往下往外卷 / 1 往上舔]…]，end 秒时嘴收好
    @discardableResult func lapping(_ a: Double, _ laps: [[Double]], _ end: Double) -> Plan {
        key(.tongue, a, laps.flatMap { l -> [[Double]] in let t = l[0], v = l[1], D = l[2]; return [[t, 0], [t + D * 0.3, v, out], [t + D * 0.66, v * 0.85], [t + D * 0.97, 0]] })
        return key(.lap, a, join(laps.flatMap { l -> [[Double]] in let t = l[0], D = l[2], k = l[3]; return [[t, k < 0 ? k : 0], [t + D * 0.4, k < 0 ? k : 0.3], [t + D * 0.7, 1], [t + D * 0.96, 1]] }, [[end, 0]]))
    }
    // 喝水：前身蹲低，嘴凑到碗沿里面，舌尖一卷一卷地往上带水；喝一阵抬头看你一眼，再低头接着喝，喝完舔嘴
    @discardableResult func drink(_ q: Ask) -> Plan {
        backOff(q, 250, 330).planted()
        let a = t
        let d = dir
        let g = goal!
        let V = (mod?.v ?? 1)
        let B = 0.28
        let n = clamp(jsRound((or(q.hold, 4)) * 0.7 / B), 4, 40)
        let m = ceil(n * 0.6)
        let t0 = 0.62
        let p0 = t0 + m * B
        let p1 = p0 + 1.25
        let t1 = p1 + (n - m) * B
        let E = t1 + 1.5
        let at = (0..<Int(n)).map { i in Double(i) < m ? t0 + Double(i) * B : p1 + (Double(i) - m) * B }
        let top = q.top ?? q.h ?? 60
        func bob(_ u: Double, _ w: Double) -> [[Double]] {
            return at.flatMap { t -> [[Double]] in [[t + 0.1, u], [t + 0.24, w]] }
        }
        func dip(_ v: Double, _ up: Double = 0) -> [[Double]] {
            return [[t0 - 0.06, v], [p0, v], [p0 + 0.42, up], [p1 - 0.42, up], [p1 - 0.04, v], [t1, v], [t1 + 0.55, 0]]
        }
        sipAt(a, q.with { $0.at = q.at ?? g.x + d * 330; $0.h = top - 8; $0.over = (q.h ?? 60) - top + 8; $0.tongue = 1 }, dip(1, 0.3))
        for c in ["n", "f"] {
            frame(c, 0)
        }
        key(.hy, a, dip(d * 0.35))
        key(.ex, a, dip(d * 5))
        key(.ey, a, dip(8))
        key(.squint, a, dip(0.34))
        lay(.hdy, a, join([[t0, 0]], bob(-3, 4), [[t1 + 0.1, 0]]))
        lay(.pit, a, join([[t0, 0]], bob(0.03, -0.03), [[t1 + 0.1, 0]]))
        key(.whisk, a, dip(0.35))
        ears(a, [[0.3, 0.1], [p0, 0.16], [p0 + 0.3, -0.15], [p1 - 0.2, -0.1], [p1 + 0.2, 0.16], [t1, 0.16], [t1 + 0.4, 0]])
        key(.tail, a, [[0.6, 0.75], [t1, 0.75], [E, 1]])
        key(.tip, a, [[0.7, 0], [1.2, 0.4], [t1, 0.4], [E, 0]])
        lapping(a, byTime(join(at.map { t -> [Double] in [t, 1, 0.27, -1] }, [[p0 + 0.3, 0.75, 0.34, 1], [t1 + 0.5, 0.9, 0.38, 1], [t1 + 0.98, 0.8, 0.36, 1]])), E)
        bites = at.map { t in (Bite(id: q.id, t: a + (t + 0.12) / V, out: 1)) }
        see(a + (p0 + 0.2) / V, 0.75)
        see(a + (t1 + 0.5) / V, 0.8)
        return done("喝水", a, E)
    }
    struct Dip { var tb, z1, up, back: Double, S: Reach }
    // 低头（目标高就立起来）用嘴够到 q.at、q.h：该退的退、该赶的赶，按时把嘴送到。hold 够着以后停多久。都是动作开始后的秒数。返回 { tb 够着的时刻, z1 回到站姿, up 立起来几成, back 脚挪了多远, S 这个高度的站法 }
    @discardableResult func dip(_ q: Ask, _ hold: Double) -> Dip {
        let a = t
        let d = dir
        let g = goal!
        let h = q.h ?? 12.0
        let S = stance(h)
        let up = clamp(S.lift)
        let need = q.at == nil ? 0.0 : d * (q.at! - g.x) - S.d
        let back = d * (clamp(g.x + d * (clamp(need + 110, -270, 0) + max(0, need - 160)), wall[0], wall[1]) - g.x)
        let off = (q.z ?? 60) - 34 - g.z, dz = nook == nil && deck.id == FLOOR.id ? off - clamp(off, -100, 100) : 0 // 一个靠里一个靠外，脖子够不过去的那段用脚挪
        let hops = ceil(max(abs(back), abs(dz)) / 160)
        let tuck = clamp(need - back, -110, 40)
        let tb = max((hops > 0 && max(abs(back), abs(dz)) > 25 ? 0.12 + 0.34 * hops : 0.32) + 0.2 * up + 0.05 * clamp(-S.headU / 28) + 0.26 * clamp((at(.hC, a) - g.hC) / 160), faced(a) * (mod?.v ?? 1))
        let z1 = tb + hold + 0.1 * up
        let now = pose(a).v
        let far = max(abs(S.hC - now.hC) - 90, abs(S.headU - now.headU) - 145) > 0 ?  EASE : out
        func P(_ n: Ch, _ v0: Double, _ v: Double) {
            key(n, a, [[tb, v, far], [tb + 0.05, v], [z1, v0]])
        }
        // 台边、箱边容得下退半步，墙不行。
        // 太近退；立起来还够不着就往前赶一步
        // 头要低到地上，路长一点
        // 四只脚都落回来
        // 身子或头要起落很多就先慢后快，不一帧冲到顶速
        if max(abs(back), abs(dz)) > 25 {
            self.hops(a, back, hops, dz)
            if dz != 0 { key(.z, a, [[tb, g.z + dz, far]]) }
        }
        key(.sip, a, [[tb, 0]])
        // 正半立着舔的，从那个高度落下来
        for (n, v) in [(Ch.hC, S.hC), (.hP, S.hP), (.headU, S.headU), (.pit, S.pit)] {
            P(n, g[n], v)
        }
        P(.cmp, g.cmp, g.cmp + S.cmp)
        P(.headF, g.headF, S.headF + tuck * (1 - up))
        P(.hy, 0, d * 0.3)
        key(.x, a, [[tb, g.x + d * (back + 14 + up * clamp(need, -70, 70) - S.cmp * C3), far], [z1, g.x + d * back]])
        if up > 0.02 {
            for (f, x, y, r) in PERCH {
                frame(f, 0)
                key(Ch(f + "0"), a, [[0.06, 0], [tb - 0.06, up], [tb + 0.08, up], [z1, 0]])
                key(Ch(f + "x"), a, [[0.05, 80], [tb - 0.04, x, out], [tb + 0.08, x], [z1, 90]])
                key(Ch(f + "y"), a, [[0.05, 50], [tb, S.hC + y, out], [tb + 0.08, S.hC + y], [z1, 42, inn]])
                key(Ch(f + "r"), a, [[tb, r], [z1, 0]])
            }
        }
        bringMouth(a, q.with { $0.h = h + 4 }, tb, 0.03, tb + 0.04, 110, z1 - 0.1 * up)
        return Dip(tb: tb, z1: z1, up: up, back: back, S: S)
    }
    // 抢着吃一口：低头一下叼住，嚼三下就吞，边嚼边抬头盯着你要下一颗。D 离胸多远：太近就缩着脖子，再近就倒着退半步
    @discardableResult func crunch(_ q: Ask) -> Plan {
        let a = t
        let g = goal!
        let d = dir
        let C = 3.0
        let D = dip(q, 0.1 + C * 0.12), tb = D.tb, z1 = D.z1, back = D.back
        let u = clamp(((q.h ?? 12.0) - 40.0) / 350.0)
        let c0 = tb + 0.1
        let c1 = c0 + C * 0.12
        let E = z1 + 0.42
        key(.ex, a, [[0.05, d * 10, out], [tb, d * 8], [tb + 0.08, 0]])
        key(.ey, a, [[0.05, 9 - 14 * u, out], [tb, 8], [tb + 0.08, 0]])
        let jaw = (0..<Int(C)).flatMap { i -> [[Double]] in [[c0 + Double(i) * 0.12 + 0.05, 0.26], [c0 + Double((i + 1)) * 0.12, 0.03]] }
        key(.yawn, a, join([[tb - 0.17, 0], [tb - 0.05, 0.55, out], [tb + 0.03, 0.04, inn], [c0, 0.03]], jaw, [[c1 + 0.05, 0]]))
        key(.roll, a, [[tb, 0], [c0, 11], [c0 + 0.14, -9], [c1, 5], [E, 0]])
        key(.whisk, a, [[tb - 0.05, 1], [c1, 0.7], [E, 0]])
        key(.pup, a, [[tb, 0.4], [c0, 0.9], [c1 + 0.3, 0.9], [E, 0]])
        licks(a, [c1 + 0.02], 0.9)
        ears(a, [[0.12, -0.3, out], [tb, 0.1], [c0 + 0.1, -0.3], [c1 + 0.3, -0.25], [E, 0]])
        if g.pose == "stand" {
            key(.tail, a, [[0.3, 1.45], [c1, 1.5], [E, 1]])
            key(.tip, a, [[0.2, 0.6], [c1 + 0.2, 0.9], [E, 0]])
        }
        bites = [Bite(id: q.id, t: a + tb / (mod?.v ?? 1))]
        see(a + (tb + 0.06) / (mod?.v ?? 1), 0.7)
        done("抢着吃", a, E)
        if abs(back) > 25 {
            goalNow()
        }
        return self
    }
    // 叼过去：低头叼起来，抬着头轻快地走到 q.to，低头放下，退半步抬头看你。东西在嘴里的那段时间写在 wantBall.carry，跟着嘴走由身体回报。q.haul(X) 把去 X 的路走通
    @discardableResult func fetch(_ q: Ask) -> Plan {
        let V = (mod?.v ?? 1)
        let a = t
        let d = dir
        let h = q.h ?? 40.0
        func jaw(_ t0: Double, _ t1: Double) {
            key(.yawn, t0, [[0.01, 0], [max(0.05, t1 - 0.14), 0.6, out], [t1, 0.1, inn]])
        }
        let up = dip(q, 0.3)
        let on = a + up.tb / V
        jaw(a + max(0, up.tb - 0.4) / V, min(0.4, up.tb))
        bites = [Bite(id: q.id, t: on)]
        goalNow()
        t = a + up.z1 / V; st("叼起来", a, t)
        let x = goal!.x
        let to = q.to ?? q.at ?? x // JS 里没说叼到哪就算出 NaN；这里就地放下，免得崩
        func at(_ s: Double) -> Double {
            return clamp(to - s * up.S.d, wall[0], wall[1])
        }
        func cost(_ s: Double) -> Double {
            return max(s * (at(s) - x), 2 * s * (x - at(s))) + (s == d ? 0 : 300)
        }
        let s = cost(d) <= cost(-d) ? d : -d
        let X = at(s)
        let D = s * (X - x)
        // 倒退慢，转身也费事，挑省事的朝向
        if D > 60 {
            _ = q.haul!(X)
            arrive(X, tr.z.end, s, Ask(pace: "叼着走", events: 0))
        } else {
            stroll(Ask(face: s))
            goalNow()
            backOff(Ask(at: to), up.S.d - 20, up.S.d)
        }
        settle()
        planted().goalNow()
        let b = t
        let dn = dip(Ask(at: to, h: h, z: q.z), 0.34)
        let off = b + (dn.tb + 0.06) / V
        wantBall = WantBall(a: a, part: "mouth", carry: [on, off], free: on + 0.12, launch: [0, 0], empty: "whiff")
        tr.yawn.to(off - 0.04, off + 0.1, 0.5, out).to(off + 0.16, off + 0.4, 0)
        t = b + dn.z1 / V
        st("放下", b, t)
        backOff(Ask(at: to), up.S.d + 40, up.S.d + 80)
        lead = 0
        see(t - 0.3, 1.5, 0.5)
        return done("抬头看你", t, 1.5)
    }
    // 盯着你不放，隔两三秒朝目标猛地一甩头，半秒就转回来，眼睛一直留在你身上；耳朵慢半拍才回正。身子不动
    @discardableResult func askLook(_ q: Ask) -> Plan {
        let a = t
        let d = dir
        let T = clamp(or(q.hold, 3.4), 1, 12)
        let s = or(q.side, d)
        let h = s * d
        let e = earOf(s)
        let f: Ch = e == .flatA ? .flatB : .flatA
        var z: (toss: [[Double]], nod: [[Double]], roll: [[Double]], hdx: [[Double]], A: [[Double]], B: [[Double]]) = ([], [], [], [], [[0.12, -0.25, out]], [[0.14, -0.2, out]])
        see(a, T - 0.25, 0.7)
        do {
            var t = 0.5
            while t < T - 0.62 {
                defer { t += 2 + 0.9 * rnd() }
                z.toss.append([t, 0]); z.toss.append([t + 0.14, s * 0.86, out]); z.toss.append([t + 0.25, s * 0.76]); z.toss.append([t + 0.5, -s * 0.05]); z.toss.append([t + 0.62, 0])
                z.nod.append([t, 0]); z.nod.append([t + 0.08, 0.9]); z.nod.append([t + 0.2, -0.3]); z.nod.append([t + 0.36, 0.5]); z.nod.append([t + 0.52, 0])
                z.roll.append([t, 0]); z.roll.append([t + 0.16, 6 * h]); z.roll.append([t + 0.5, 0])
                z.hdx.append([t, 0]); z.hdx.append([t + 0.16, 22 * h, out]); z.hdx.append([t + 0.26, 18 * h]); z.hdx.append([t + 0.52, 0])
                z.A.append([t + 0.03, -0.25]); z.A.append([t + 0.2, 0.5, out]); z.A.append([t + 0.5, 0.42]); z.A.append([t + 0.8, -0.25])
                z.B.append([t + 0.05, -0.2]); z.B.append([t + 0.22, 0.16]); z.B.append([t + 0.5, 0.1]); z.B.append([t + 0.75, -0.2])
            }
        }
        key(.toss, a, z.toss)
        key(.nod, a, z.nod)
        key(.roll, a, z.roll)
        key(.hdx, a, z.hdx)
        key(e, a, join(z.A, [[T, 0]]))
        key(f, a, join(z.B, [[T, 0]]))
        key(.ex, a, [[0.05, 0], [T, 0, lin]])
        key(.hdy, a, [[0.2, 16, out], [T - 0.3, 14], [T, 0]])
        key(.pup, a, [[0.2, 0.9], [T - 0.3, 0.85], [T, 0]])
        key(.sad, a, [[0.3, 0.32], [T - 0.3, 0.32], [T, 0]])
        key(.whisk, a, [[0.2, 0.7], [T - 0.3, 0.6], [T, 0]])
        if goal.pose == "stand" {
            key(.tail, a, [[0.4, 1.55], [T - 0.3, 1.5], [T + 0.2, 1]])
            key(.tip, a, [[0.4, 0.6], [T - 0.3, 0.6], [T, 0]])
        } else {
            key(.tailF, a, [[0.4, 1], [T - 0.2, 1], [T + 0.4, 0]])
            key(.tip, a, [[0.5, 0], [0.8, 0.8], [T - 0.3, 0.8], [T, 0]])
        }
        return done("盯着你，往那边甩头", a, T + 0.3)
    }
}
