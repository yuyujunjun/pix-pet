// 由 tools/port.js 从 anim/climb.js 转来，再手工校过
import Foundation
// 跳、爬、窄处挪步、在台沿上往下看。给的都是数字：要落到哪块平面（deck）、哪个位置，从哪起跳由身体算好（way.js）。
// leap：蓄力、蹬出、抛物线、前爪先落、后脚跟上。跳进跳出、跳上、跳下是同一段。
// hang：差一点够不着时，前爪扒住沿挂着；接着要么 hoist，后腿蹬两下爬上去，要么 slip，蹬几下没上去，滑下来。
// balk：蹲好了又没跳。stroll：窄处直着挪步。
let HANG = 330.0
// 扒住沿时，身体脚下那条线在沿下面多少
// 立着扒的两种样子：N 几下，B 一下多久，lean 身子往后让多少，up 胸抬多高，top、low 爪子从哪拉到哪，call 扒完回头看你叫多久
private struct Rake { var label: String, N: Int, B: Double, lean: Double, up: Double, hP: Double, top: Double, low: Double, squint: Double, ear: Double, call: Double }
private let RAKE = [
    "claw": Rake(label: "磨爪", N: 7, B: 0.36, lean: -104, up: 424, hP: 226, top: 424, low: 296, squint: 0.45, ear: 0.35, call: 0),
    "door": Rake(label: "扒门", N: 5, B: 0.19, lean: -84, up: 392, hP: 214, top: 396, low: 306, squint: 0, ear: -0.15, call: 0.8)]
/// 一段腾空：dy 落处比起处高多少，up 到最高点几秒，T 全程几秒，h 弦上的鼓起，v0、v1 离地和落地的速度
struct Arc { var dy: Double, up: Double, T: Double, h: Double, v0: Double, v1: Double
    /// 离地后 t 秒比起跳处高多少
    func at(_ t: Double) -> Double { GRAV * t * (up - t / 2) } }
/// 扒住沿的那一刻：见 hang
private struct Hung { var b: Double, off: Double, on: Double, X: Double, F: [String], yT: Double
    func y(_ u: Double) -> Double { yT - HANG * u } }
extension Plan {
    // x 处如果已经伸出面外，爪子最低能到哪（相对脚下的面，负数是往下）
    func drop(_ x: Double, _ t: Double) -> Double {
        let s = placeAt(t).deck
        if x >= s.x0 && x <= s.x1 {
            return 0.0
        }
        var y = 0.0
        for q in planes {
            if q.y < s.y && x >= q.x0 && x <= q.x1 {
                y = max(y, q.y)
            }
        }
        return y - s.y
    }
    // 直着挪到 x：近的不转身，倒着、往前小步挪；远的先原地转过去。face 最后朝哪边
    @discardableResult func stroll(_ g: Ask = Ask()) -> Plan {
        let k = tr
        let x0 = k.x.end
        let x = clamp(g.x ?? x0, room[0], room[1])
        let D = x - x0
        let s = sign(D)
        let face = or(g.face, (abs(D) > 150 ? s : dir))
        if g.brake != nil {
            return self
        }
        if abs(D) > 150 && s != dir {
            pivot(dir, x0 + dir * 26, "原地转身")
        }
        let a = t
        let d = dir
        let go = x - k.x.end
        if abs(go) > 16 {
            let T = 0.25 + abs(go) / 165
            let back = go * d < 0
            k.x.to(a, a + T, x, .leap)
            k.nod.to(a, a + 0.16, 0.6).to(a + 0.16, a + 0.4, 0)
            k.headU.to(a, a + 0.3, 104).to(a + T - 0.2, a + T + 0.2, 112)
            k.tail.to(a, a + 0.4, 1.05)
            let e = gait(a + 0.02, a + T, 0.86, 28, back ? (d < 0 ? [.RF, .LH, .LF, .RH] : [.LF, .RH, .RF, .LH]) : nil)
            st("挪步", a, max(e, a + T))
            t = max(e, a + T) + 0.05
        }
        if face != dir {
            pivot(dir, k.x.end + dir * 26, "原地转身")
        }
        return self
    }
    // 看准：往上跳先抬头盯住落脚的地方；往下跳探出头，近侧前爪顺着沿往下够一下
    @discardableResult func sight(_ dy: Double, _ s0: Double? = nil) -> Plan {
        let s = s0 ?? 1
        if s < 0.3 {
            return self
        }
        // 急得不看
        let a = t
        let k = tr
        let d = dir
        let x = k.x.end
        let u = clamp(abs(dy) / 260, 0.55, 1)
        k.ex.to(a, a + 0.08, d * 9)
        if dy > 0 {
            let D = (0.5 + 0.3 * u) * s
            k.ey.to(a, a + 0.08, -11)
            k.nod.to(a + 0.06, a + 0.34, -1.1 * u)
            k.headU.to(a + 0.04, a + 0.4, 112 + 34 * u)
            k.headF.to(a + 0.04, a + 0.4, 62)
            k.hC.to(a + 0.08, a + 0.5, 256 + 26 * u)
            k.x.to(a + 0.1, a + 0.55, x - d * 10)
            twitch(a + 0.12, 2, -0.35)
            k.pup.to(a + 0.1, a + 0.4, 0.7)
            st("看准", a, a + D)
            t = a + D
        } else {
            let D = max(0.85 * min(1, s / 0.68), (0.95 + 0.25 * u) * s)
            k.ey.to(a, a + 0.08, 11)
            k.nod.to(a + 0.05, a + 0.32, 1)
            k.headU.to(a + 0.05, a + 0.5, 6).to(a + D - 0.25, a + D, 74)
            k.headF.to(a + 0.05, a + 0.5, 128).to(a + D - 0.25, a + D, 92)
            k.hC.to(a + 0.08, a + 0.55, 196)
            k.hP.to(a + 0.1, a + 0.55, 258)
            k.x.to(a + 0.1, a + 0.55, x + d * 16)
            k.tail.to(a + 0.1, a + 0.6, 0.8)
            k.pup.to(a + 0.1, a + 0.4, 0.6)
            let low = min(0.72, D - 0.42)
            let dip = clamp((low - 0.36) / 0.3)
            // 先提过台沿再收回来；急着看一眼就不往下够
            frame("n", 0)
            key(.n0, a, [[0.3, 0], [0.5, 1], [D - 0.2, 1], [D, 0]]).key(.nx, a, [[0.02, 70], [0.56, 128], [D - 0.22, 122], [D, 40]]).key(.ny, a, [[0.02, 40], [0.36, 34], [low, 34 - 78 * dip, inn], [D - 0.14, 46]]).key(.nr, a, [[0.4, 0], [0.7, -34], [D - 0.3, -30], [D, 0]])
            st("探头往下看", a, a + D)
            t = a + D
        }
        return self
    }
    // 蓄力：先看准落点、压下去、重心一直往后坐，胯晃两下。整段都在动，没有停住的平台。o.eye 眼睛往上还是往下
    @discardableResult func coil(_ eye: Double, _ s0: Double? = nil) -> Plan {
        let s = s0 ?? 1
        let a = t
        let k = tr
        let d = dir
        let x0 = k.x.end
        k.hC.to(a, a + 0.56 * s, 190).to(a + 0.4 * s, a + 0.84 * s, 172)
        k.hP.to(a, a + 0.6 * s, 200).to(a + 0.44 * s, a + 0.86 * s, 168)
        k.x.to(a, a + 0.4 * s, x0 - d * 30).to(a + 0.4 * s, a + 0.88 * s, x0 - d * 62)
        k.headF.to(a, a + 0.34 * s, 96).to(a + 0.34 * s, a + 0.86 * s, 88)
        k.headU.to(a, a + 0.5 * s, 118).to(a + 0.4 * s, a + 0.84 * s, 86)
        k.ey.to(a, a + 0.14 * s, eye).to(a + 0.72 * s, a + 0.9 * s, 0)
        k.ex.to(a, a + 0.1 * s, d * 8).to(a + 1.1 * s, a + 1.4 * s, 0)
        k.wig.to(a + 0.3 * s, a + 0.46 * s, 1.3).to(a + 0.74 * s, a + 0.88 * s, 0)
        k.tail.to(a, a + 0.5 * s, 0.5).to(a + 0.5 * s, a + 0.86 * s, 0.34)
        st("蓄力", a, a + 0.9 * s, a + 2.7 * s)
        t = a + 0.9 * s
        return self
    }
    // 离地到落下。yT 脚下那条线要到的高度，clear 最高点比高的一头再高多少。返回腾空时长、弦上的鼓起、到最高点的时间，at(离地后几秒) 比起跳处高多少
    func arc(_ yT: Double, _ clear: Double) -> Arc {
        let y0 = tr.fl.end
        let up = sqrt(2 * (max(yT - y0, 0) + clear) / GRAV)
        let T = up + sqrt(2 * (max(y0 - yT, 0) + clear) / GRAV)
        return Arc(dy: yT - y0, up: up, T: T, h: GRAV * T * T / 8, v0: GRAV * up, v1: GRAV * (T - up))
    }
    // 离地：off 起腾空 A（见 arc），线走到 yT。胸从 c[0]、胯从 p[0] 蹬起来，最高抬到 c[1]、p[1]。返回落地的时刻
    @discardableResult func launch(_ off: Double, _ A: Arc, _ yT: Double, _ c: [Double] = [], _ p: [Double]? = nil) -> Double {
        let k = tr
        let on = off + A.T
        jumps.append(Jump(a: off, b: on, h: A.h, dy: A.dy))
        k.fl.to(off, on, yT, .lin)
        if let p {
            push(k.hP, off + 0.07, p[0], p[1], A.v0)
            push(k.hC, off - 0.05, c[0], c[1], A.v0)
        }
        return on
    }
    // 腾空时的四只脚：近侧先走，前爪先离地先落，后脚跟上。land 每只落在哪，R 前后脚悬着的样子，lift 已经离地的各自什么时候离的
    func fling(_ b: Double, _ off: Double, _ on: Double, _ land: (Foot) -> P2, _ R: [[Double]], _ lift: [Foot: Double]?, _ lead: Double = 0.02) {
        let sides: [String] = dir < 0 ? ["L", "R"] : ["R", "L"]
        for (j, e) in ["F", "H"].enumerated() {
            for (i, s) in sides.enumerated() {
                let f = Foot(s + e), n = Double(i)
                step(f, or(lift?[f], j != 0 ? off + 0.04 + n * 0.02 : b + lead + n * 0.03), on + (j != 0 ? 0.06 : -0.05) + n * 0.03, land(f), 0, R[j])
            }
        }
    }
    // 落地：前爪先到，胸压下去，胯随后沉，再弹回 c1、p1（不给就停在沉下去的地方）。c、p 触地时多高，m 最多各沉多少
    func touch(_ on: Double, _ onP: Double, _ v: Double, _ C: [Double], _ P: [Double]) { // C [c, mc, c1]，P [p, mp, p1]
        let k = tr
        let a = sink(k.hC, on, C[0], v, C[1])
        let b = sink(k.hP, onP, P[0], v, P[1])
        if C.count > 2 {
            k.hC.to(a - 0.04, a + 0.4, C[2])
            k.hP.to(b - 0.06, b + 0.24, P[2])
        }
    }
    // 前身慢慢撑起来，后身一沉到底马上弹回：错开，不同时停住
    // 吓一跳：没有预备，从眼下的样子四只脚一起弹开；正走着、跑着，就带着那时的速度往旁边落，弓着身子落在离声音远一步的地方，炸着毛愣住，盯着那边。side 声音在哪边，没有就原地；让不开也原地
    @discardableResult func startle(_ q: Ask) -> Plan {
        let a = t
        let k = tr
        let d = dir
        let v0 = k.x.rate(a, 0.001)
        let go = abs(v0) > 40 ? 0.8 * v0 : 0.0
        let g = aim("stand")
        var lift: [Foot: Double] = [.LF: a + 0.1, .RF: a + 0.11]
        poseTo(a, 0.26, Ask(fly: true))
        if truthy(go) {
            for c in [k.x, k.z] {
                c.cut(a, 0.1)
            }
        }
        // 蹬地这一下把原来的速度换成弹开的速度
        let X = k.x.end
        let A = arc(deck.y, 45 + 45 * clamp(q.k ?? 1, 0.5, 1.4))
        let off = a + 0.1
        let on = off + A.T
        let E = on - a + 0.66
        let z = clamp(X - (or(q.side, 0)) * 170.0 + go * (A.T + 0.11), room[0], room[1]) - X
        let D = abs(z) < 60 ? 0.0 : z
        let s = 0.12 + max(0, abs(D) / (A.T + 0.11) - 320) / 8000
        let W = D / (A.T + 0.05 + s / 2)
        // 落得越快，收住得越久
        for f in FEET {
            steps[f] = steps[f].filter { q in q.a <= a }
            // 还没迈的步子不迈了
            let c = foot(f, a)
            if c.lock {
                continue
            }
            steps[f].append(Step(a: a, b: a, p: P2(c.x, c.z), q: P2(c.x, c.z), y1: c.h + at(.fl, a)))
            lift[f] = a
        }
        // 正悬着的脚从悬着的地方直接收起来
        k.x.to(a, off, X + W * 0.05, inn).to(off, on, X + W * (A.T + 0.05), .lin).to(on, on + s, X + D, .stop)
        launch(off, A, deck.y)
        for (c, h) in [(Ch.hC, 244.0), (Ch.hP, 250.0)] {
            k[c].to(a, off, g[c] + A.v0 * 0.05, inn).to(off + 0.05, on - 0.05, h)
        }
        k.arch.to(a, off + 0.14, 95, out).to(on - 0.12, on + 0.1, 42).to(a + E - 0.3, a + E, 0)
        fling(a, off, on, { home($0, on + 3) }, [[44, -186], [-44, -182]], lift)
        touch(on - 0.05, on + 0.07, A.v1, [244, 60, g.hC], [250, 60, g.hP])
        lock(a, on + 0.12, "airborne", 0.14)
        ears(a, [[0.07, 1.1, out], [E - 0.3, 0.9], [E, 0]]).key(.puff, a, [[0.05, 0], [0.2, 0.6, out], [E - 0.25, 0.5], [E, 0]]).key(.pup, a, [[0.08, 1, out], [E - 0.2, 0.9], [E, 0]]).key(.tail, a, [[0.16, 1.6, out], [E - 0.3, 1.5], [E, 1]]).key(.hdy, a, [[0.1, -20, out], [0.3, 6], [E, 0]])
        goalNow()
        stareAt(on - 0.1, q.at != nil ? q : Ask(at: X + D + or(q.side, d) * 500, h: 150), [[0.04, 0], [0.2, 1, out], [0.55, 1], [0.76, 0]], 0.2)
        return done("吓一跳", a, E)
    }
    // 被捏着后颈提起来：后颈先上去，胸跟着，屁股和后腿最后离地，坠成一长条，斜对着人。成年猫多半一动不动：眼睛睁圆，只有尾巴尖在晃，后腿偶尔蹬一下。已经提着就从此刻的样子接着垂
    @discardableResult func lifted() -> Plan {
        let a = t, k = tr, d = dir, held = lastStep(.LH).dangle != nil
        if !held {
            aim("stand"); poseTo(a, 0.3, Ask(fly: true)); for c in [k.x, k.z] { c.cut(a, 0.1) }
            let was = FEET.map { f in (f, foot(f, a)) }
            for (f, c) in was { let s = a + (f.front ? 0 : 0.1); steps[f] = steps[f].filter { $0.a <= a }; steps[f].append(Step(a: s, b: s, p: P2(c.x, c.z), q: P2(c.x, c.z), y0: c.h + at(.fl, a), y1: deck.y, dangle: f.front ? P3(f.left == (d < 0) ? 74 : 92, 40, f.left == (d < 0) ? -168 : -150) : P3(f.left == (d < 0) ? 0 : 62, 50, f.left == (d < 0) ? -226 : -196))) }
        }
        let y = d < 0 ? PI - 0.95 : 0.95, x = k.x.end, H = 50.0
        key(.fl, a, [[0.42, deck.y + 100]]).key(.hC, a, held ? [[0.3, 484]] : [[0.3, 506, out], [0.5, 484]]).key(.hP, a, [[0.08, at(.hP, a)], [0.46, 232], [0.62, 246]])
        key(.cmp, a, [[0.4, 148 - H]]).key(.yawC, a, [[0.34, y]]).key(.yawP, a, [[0.08, at(.yawP, a)], [0.46, y]]).key(.headF, a, [[0.3, 30]]).key(.headU, a, held ? [[0.4, 96]] : [[0.14, 84], [0.4, 96]])
        if !held { key(.x, a, [[0.4, x + d * 20]]) }
        ears(a, [[0.14, 0.45, out], [0.7, 0.3], [3, 0.3]]).key(.pup, a, [[0.12, 0.8, out], [3, 0.8]]).key(.tail, a, [[0.45, 0.3], [1.5, 0.42], [3, 0.3]]).key(.tip, a, [[0.6, 0.25], [1.2, 0.8], [1.9, 0.3], [2.5, 0.75], [3, 0.25]])
        key(.kick, a, [[1.35, 0], [1.5, 0.8, out], [1.66, -0.1], [1.8, 0.55], [2.05, 0]]).key(.wPx, a, [[0.5, d * 22], [0.95, -d * 12], [1.5, d * 8], [2.2, -d * 6], [3, 0]])
        see(a + 0.05, 3.1); blinkAt(a + 2.55); goalNow()
        return done("被提着", a, 3)
    }
    // 放下来：后脚先够着地，屁股往下一沉接住身子，前脚跟着落，再把胸撑起来；站稳了抖一下毛
    @discardableResult func setDown() -> Plan {
        let a = t, k = tr, d = dir, held = lastStep(.LH).dangle != nil, x = k.x.end - (held ? d * 20 : 0), g = aim("stand"), y = d < 0 ? PI - 0.3 : 0.3, b = a + 0.26
        key(.fl, a, [[b - a, deck.y, inn]]).key(.hP, a, [[b - a, 205], [0.4, 172, out], [0.72, g.hP + 6], [0.85, g.hP]]).key(.hC, a, [[0.2, min(470, at(.hC, a))], [0.5, 206, inn], [0.6, 192, out], [0.86, g.hC]])
        key(.cmp, a, [[0.16, 98], [0.5, 0]]).key(.x, a, [[0.2, k.x.end], [0.5, x]]).key(.yawP, a, [[0.34, y]]).key(.yawC, a, [[0.1, at(.yawC, a)], [0.5, y]]).key(.headF, a, [[0.5, 92], [0.86, g.headF]]).key(.headU, a, [[0.5, 84], [0.86, g.headU]])
        for f in FEET { let s = f.front ? a + 0.16 : a, e = f.front ? a + 0.46 + (f.left == (d < 0) ? 0.05 : 0) : b + (f.left == (d < 0) ? 0 : 0.03); if lastStep(f).dangle != nil { setDown(f, s, e, home(f, a + 1)) } }
        key(.pup, a, [[0.6, 0]]).key(.tip, a, [[0.3, 0]]).key(.tail, a, [[0.5, 0.8], [0.9, 1]]); ears(a, [[0.6, 0]]); goalNow()
        t = a + 0.62; return shake()
    }
    // 蹬地：身体从蹲着的高度 lo 加速抬起，到离地那一刻正好是起跳速度 v；最高抬到 hi。落地：带着速度 v 往下沉，匀减速停住，最多沉 max
    @discardableResult func push(_ track: Track, _ off: Double, _ lo: Double, _ hi: Double, _ v: Double) -> Double {
        let d = min(hi - lo, v * 0.15 / 2)
        track.to(off - 2 * d / v, off, lo + d, inn)
        return lo + d
    }
    @discardableResult func sink(_ track: Track, _ on: Double, _ h: Double, _ v: Double, _ most: Double) -> Double {
        let d = clamp(v * 0.13 / 2, 26, most)
        track.to(on, on + 2 * d / v, h - d, .stop)
        return on + 2 * d / v
    }
    // o：hot 带着速度起跳 { V, lift }，carry 落地不停、速度留给下一段；x 落处，z 纵深，deck 落在哪块平面（省略就是原来这块），nook 跳进什么里面、null 是跳出来（省略就是没有进出），clear 见 arc，wait 看准和蓄力的长短（1 平常），look 看准另有长短
    @discardableResult func leap(_ o: Ask) -> Plan {
        let dy = (o.deck ?? deck).y - deck.y
        if o.deck != nil {
            sight(dy, o.look ?? o.wait)
        }
        coil(o.nook != nil ? -5 : o.deck != nil ? -10 * sign(dy) : -2, o.wait)
        return fly(o)
    }
    // 蹬出、抛物线、落地。从蹲好的姿势开始；o.hold 落地后不站起来（接着按东西），o.fore 远侧前爪落在身前多远
    @discardableResult func fly(_ o: Ask) -> Plan {
        let k = tr
        let d = dir
        let deck = o.deck ?? self.deck
        let yT = deck.y
        let dy = yT - self.deck.y
        let free = o.deck != nil
        let cross = o.cross || o.nook != nil
        let b = t
        let off = b + 0.19
        let A = arc(yT, o.clear ?? (dy > 0 ? 62.0 : 30.0))
        let on = off + A.T
        let x1 = o.x!
        // 前身先起，后腿蹬直，再离地
        // 身体顺着去的方向：s0 离地时抬头多少，s1 落地前。都是角度的正弦
        let J = o.hot
        let C = o.carry, hold = truthy(o.hold)
        let slow = C ? 0 : 0.2 / 3
        let Vx = J.map { max(60, abs(x1 - k.x.end) - $0.V * 0.095) / (A.T + 0.095 + slow) } ?? (abs(x1 - k.x.end) / (A.T + 0.19 / 2 + slow))
        let s0 = free ? sin(clamp(0.8 * atan2(GRAV * A.up, Vx), 0, 0.85)) - (dy < 0 ? 0.3 : 0) : 0.0
        let s1 = free ? (dy > 0 ? 0.2 : -sin(clamp(0.5 * atan2(GRAV * (A.T - A.up), Vx), 0, 0.38))) : 0.0
        func short(_ s: Double) -> Double {
            return 148 * (1 - sqrt(1 - s * s))
        }
        let p0 = k.hP.end
        let p1 = J != nil ? p0 + 110 : 246.0
        launch(off, A, yT, [k.hC.end, min(p1, p0 + A.v0 * 0.075) + 200 * s0], free ? [p0, p1] : nil)
        if !(free) {
            k.hC.to(b, b + 0.24, 290)
            k.hP.to(b + 0.05, b + 0.3, 262)
        }
        k.cmp.to(b, b + 0.26, short(s0))
        k.arch.to(b, b + 0.22, 30).to(b + 0.26, on - 0.02, dy > 0 ? 40 : -12).to(on + 0.06, on + 0.5, 0)
        if free {
            let v = d * Vx
            let z = o.z ?? k.z.end
            let X = k.x.end
            if let J {
                k.x.curve(b, off, (0..<13).map { i in let t = 0.19 * Double(i) / 12; return X + d * (J.V * t + (Vx - J.V) * t * t / 0.38) }, 0.19 / 12.0)
            } else {
                k.x.to(b, off, X + v * 0.095, inn)
            }
            let X1 = k.x.end + v * A.T
            k.x.to(off, on, X1, .lin)
            if C {
                k.x.to(on, on + 0.1, X1 + v * 0.1, .lin)
            } else {
                k.x.to(on, on + 0.2, x1, out)
            }
            let dz = z - k.z.end
            let Z = max(0, dz)
            let out1 = 1 - sqrt(1 - min(1, 155 / (abs(dz) + 0.000001)))
            let on1 = dy < 0 ? min(on, off + 1.5 * A.up / out1) : on
            let lean = clamp(dz * 0.19 / (0.19 + on1 - off), -40, 40)
            // 身子让开前沿（台面半深加身宽）走到弧线的几成；台面越靠里剩下的越可以慢慢走
            if dy < 0 {
                k.z.to(b, off, k.z.end + lean, inn).to(off, on1, z, .stop)
            } else {
                // 蹬地时就开始往外带，不在离地那一帧窜出去
                k.z.to(off, on, z, .lin)
            }
            if Z > 80 {
                for (c, u) in [(Ch.yawC, 0.0), (Ch.yawP, 0.06)] {
                    let y = k[c].end
                    k[c].to(b + u, off + 0.1 + u, y + d * min(0.6, atan2(Z, abs(x1 - X)))).to(off + 0.5 * A.T + u, on - 0.04, y)
                }
            }
        } else {
            // 往前跳出来：身子转向真正要去的方向，落地前转回
            // 往下落到台面以下之前，纵深已经让开台沿
            k.x.to(b, on + 0.1, x1, .leap)
            if let z = o.z { k.z.to(off, on, z, .lin) }
        }
        // 腾空时水平方向匀速
        k.headF.to(b, off, 94)
        k.headU.to(b, off, 112).to(on - 0.12, on, hold ? 140 : 92)
        if !hold {
            k.headF.to(on - 0.1, on + 0.5, 74)
            k.headU.to(on, on + 0.12, 92).to(on + 0.16, on + 0.5, 112)
        }
        k.tail.to(b, off + 0.22, 1.4)
        if !hold {
            k.tail.to(on, on + 0.5, 0.8)
        }
        if free {
            k.nod.to(b, off, 0)
            if !hold {
                k.tail.to(on + 0.5, on + 0.9, 1)
                k.pup.to(on, on + 0.5, 0)
            }
        }
        let hc = 212 + 118 * s1
        let hp = 262 - (s1 < 0 ? -110 : 118) * s1
        let q = [off + 0.12, on - 0.03]
        // 胯本来就晚落地，再抬高后腿就成了柱子
        k.hC.to(free ? off - 0.05 : q[0], free ? on - 0.05 : q[1], hc)
        k.hP.to(free ? off + 0.07 : q[0], free ? on + 0.07 : q[1], hp)
        k.cmp.to(off + 0.12, on - 0.03, short(s1)).to(on, on + 0.26, 0)
        lock(b + (J != nil ? 0 : 0.06), on + (C ? 0.1 : 0.2), "airborne", C ? 0 : 0.14)
        // 前爪离地到落地压到最低；之前是蓄力，可以取消
        place(cross ? on : off + A.up, deck, cross ? o.nook : nook)
        func land(_ f: Foot) -> P2 {
            let q = home(f, on + 3)
            if !f.front { return hold ? P2(q[0] + d * 24, q[1]) : q }
            if let fore = o.fore, fore != 0, f == (d < 0 ? .RF : .LF) { return P2(x1 + d * fore, q[1]) }
            return P2(q[0] + d * 14, q[1])
        }
        let R: [[Double]] = free ? (dy > 0 ? [[72, -146, 104, -146], [-132, -178, 84, -118]] : [[122, -176], [-104, -120]]) : [[96, -92], [-88, -128]]
        fling(b, off, on, land, R, J?.lift, J != nil ? -0.02 : free ? 0.02 : 0.06)
        if hold {
            // 落地的样子由接着的动作自己排
        } else if free {
            touch(on - 0.05, on + 0.07, A.v1, C ? [hc, hc - 128] : [hc, hc - 128, 256], [hp, hp - 172, 262])
        } else {
            k.hC.to(on - 0.03, on + 0.12, 166).to(on + 0.14, on + 0.36, 246).to(on + 0.38, on + 0.72, 232)
            k.hP.to(on + 0.02, on + 0.2, 176).to(on + 0.23, on + 0.46, 250).to(on + 0.48, on + 0.84, 236)
        }
        if cross {
            if o.nook != nil {
                k.tailIn.to(on, on + 0.5, 1)
            } else {
                k.tailIn.to(b, off + 0.2, 0)
            }
            k.push.to(on - 0.05, on + 0.08, 1).to(on + 0.1, on + 0.6, 0)
        }
        if !hold && !C {
            blinkAt(on + 0.16)
        }
        let nm = o.nook != nil ? "跃入" : hold ? "扑出" : free ? (dy > 0 ? "跳上" : "跳下") : "跃出"
        st(nm, b, on + 0.12, on + 1.1)
        if C {
            lap(Lap(g: "zoom", t0: on, tA: on, t1: on + 0.101, T: 0.5, phi0: 0.58, d: d))
            hot = Hot(V: Vx, phi: 0.78)
            t = on + 0.1
            return self
        }
        st("落稳", on + 0.12, on + 1.1)
        t = on + (free ? 0.8 : 1.1)
        return self
    }
    // 差一点够不着：跳到胸口齐沿，两只前爪扒住。返回扒住的时刻、那时身体在哪
    private func hang(_ o: Ask) -> Hung {
        let k = tr
        let d = dir
        let yT = o.deck!.y
        let e = o.edge!
        sight(yT - deck.y, o.look ?? o.wait)
        coil(-10, o.wait)
        let b = t
        let off = b + 0.19
        let A = arc(yT - HANG, 6)
        let on = launch(off, A, yT - HANG, [172, 340], [168, 240])
        let X = e - d * 168
        let v = (X - k.x.end) / (A.T + 0.095)
        k.x.to(b, off, k.x.end + v * 0.095, inn).to(off, on, X, .lin)
        k.z.to(off, on, o.z!, .lin)
        k.hC.to(off - 0.05, on - 0.05, 382).to(on, on + 0.2, 366)
        k.hP.to(off + 0.07, on + 0.07, 150).to(on + 0.07, on + 0.28, 138)
        k.cmp.to(b, b + 0.28, 84)
        k.headU.to(b, off + 0.1, 118)
        k.headF.to(b, off + 0.1, 70)
        k.nod.to(b, off + 0.1, -0.8)
        k.tail.to(b, off + 0.2, 1.3)
        k.arch.to(b, b + 0.2, 8)
        let F = d < 0 ? ["L", "R"] : ["R", "L"]
        for (i, s) in F.enumerated() {
            let z = home(Foot(s + "F"), on + 3)[1]
            step(Foot(s + "F"), b + 0.02 + Double(i) * 0.03, on - 0.06 + Double(i) * 0.07, P2(e + d * Double(52 + 22 * i), z), 0, [132, 30])
            lastStep(Foot(s + "F")).y1 = yT // 这一步落在台面上，人还没上去
        }
        k.lash.to(on, on + 0.2, 0.5)
        k.squint.to(on + 0.05, on + 0.2, 0.35)
        blinkAt(on + 0.02)
        twitch(on + 0.04, 2, 0.8)
        st("跳上", b, on)
        return Hung(b: b, off: off, on: on, X: X, F: F, yT: yT)
    }
    // 扒住以后，后腿蹬两下，肚子贴着沿翻上去
    @discardableResult func hoist(_ o: Ask) -> Plan {
        let H = hang(o), b = H.b, off = H.off, on = H.on, X = H.X, F = H.F, y = H.y
        let k = tr
        let d = dir
        let g1 = on + 0.3
        let g2 = g1 + 0.42
        let T1 = g2 + 0.5
        place(g2 + 0.24, o.deck!, nook)
        // 挂住 → 蹬第一下 → 蹬第二下 → 上来
        // 挂住时往下一坠，两下蹬上去，每一下先快后慢
        k.fl.to(on, on + 0.16, y(1.07), out).to(on + 0.16, g1, y(1.05)).to(g1, g1 + 0.3, y(0.72), out).to(g1 + 0.3, g2, y(0.74)).to(g2, g2 + 0.46, y(0), .ease)
        k.x.to(g1, g1 + 0.3, X + d * 34, out).to(g2, T1 + 0.18, o.x!)
        k.hC.to(g1, g1 + 0.3, 344).to(g2, g2 + 0.46, 214).to(T1, T1 + 0.4, 256)
        k.hP.to(g1, g1 + 0.3, 170).to(g2, g2 + 0.5, 236).to(T1 + 0.05, T1 + 0.45, 262)
        k.cmp.to(g2, g2 + 0.46, 0)
        k.wig.to(g1, g1 + 0.1, 1).to(g2 + 0.2, g2 + 0.4, 0)
        k.headU.to(g2, g2 + 0.4, 92).to(T1, T1 + 0.4, 112)
        k.headF.to(g2, g2 + 0.4, 88).to(T1, T1 + 0.4, 78)
        k.nod.to(g1, g2, 0)
        k.lash.to(g2, g2 + 0.4, 0)
        k.squint.to(g2, g2 + 0.3, 0)
        k.tail.to(g2, T1 + 0.3, 1)
        k.arch.to(g2, g2 + 0.3, 14).to(T1, T1 + 0.3, 0)
        for (i, s) in F.enumerated() {
            step(Foot(s + "H"), off + 0.04 + Double(i) * 0.02, g2 + 0.4 + Double(i) * 0.1, home(Foot(s + "H"), T1 + 3), 0, [-34, -168])
            lastStep(Foot(s + "H")).kick = [3.2, Double(i) * 0.5]
            step(Foot(s + "F"), g2 + 0.12 + Double(i) * 0.17, g2 + 0.29 + Double(i) * 0.19, home(Foot(s + "F"), T1 + 3), 26)
        }
        // 近侧先挪上去接住，远侧紧跟着，不被身子甩在后头
        lock(b + 0.06, T1 + 0.12, "airborne", 0.14)
        st("扒着沿往上爬", on, T1 + 0.1)
        st("落稳", T1 + 0.1, T1 + 0.55)
        t = T1 + 0.55
        k.pup.to(T1, T1 + 0.4, 0)
        k.ex.to(T1, T1 + 0.1, 0)
        return self
    }
    // 扒住以后蹬了几下没上去：爪子一点点往外滑，掉下来站稳，扭头看看别处，低头舔两口，像没这回事
    @discardableResult func slip(_ o: Ask) -> Plan {
        let z0 = tr.z.end
        let H = hang(o), b = H.b, off = H.off, on = H.on, X = H.X, F = H.F, y = H.y
        let k = tr
        let d = dir
        let e = o.edge!
        let g = [on + 0.26, on + 0.72, on + 1.12]
        let c = on + 1.5
        let y0 = deck.y
        k.fl.to(on, on + 0.16, y(1.06), out).to(on + 0.16, g[0], y(1.04))
        for (i, t) in g.enumerated() { k.fl.to(t, t + 0.2, y([0.78, 0.84, 0.95][i]), out).to(t + 0.2, i + 1 < g.count ? g[i + 1] : c, y([1.02, 1.05, 1.08][i]), inn) }
        for t in g[0..<2] { k.x.to(t, t + 0.2, X + d * 16, out).to(t + 0.2, t + 0.4, X) }
        k.wig.to(g[0], g[0] + 0.1, 1.2).to(c - 0.1, c, 0)
        let A = arc(y0, 0)
        let on2 = launch(c, A, y0)
        let l = max(on2, c + 0.3)
        let x1 = X - d * 74
        // 后脚先着地，前爪从沿上落下来要这么久
        k.x.to(c, l, x1)
        k.z.to(c, on2 + 0.1, z0)
        k.cmp.to(c, l, 0)
        k.hC.to(c, l - 0.05, 240, inn)
        k.hP.to(c, on2 + 0.07, 216)
        k.headU.to(c, l, 96)
        k.headF.to(c, l, 82)
        k.nod.to(g[0], g[0] + 0.3, -0.5).to(c, on2, 0)
        k.lash.to(on2, on2 + 0.4, 0)
        k.squint.to(c, c + 0.1, 0)
        for (i, s) in F.enumerated() {
            let f = Foot(s + "F")
            let q = lastStep(f).q
            step(f, c - 0.42 + Double(i) * 0.1, c - 0.02, P2(e + d * Double(6 + 8 * i), q[1]), 0)
            lastStep(f).y1 = o.deck!.y
            step(Foot(s + "H"), off + 0.04 + Double(i) * 0.02, on2 + 0.03 + Double(i) * 0.04, home(Foot(s + "H"), on2 + 3), 0, [-34, -168])
            lastStep(Foot(s + "H")).kick = [4.6, Double(i) * 0.5]
            step(f, c + Double(i) * 0.03, l - 0.04 + Double(i) * 0.04, home(f, l + 3), 0, [130, 40, 112, -150])
        }
        let a = l + 0.25
        touch(l - 0.05, on2 + 0.07, max(A.v1, 650), [240, 80, 256], [216, 50, 262])
        lock(b + 0.06, l + 0.1, "airborne", 0.14)
        st("蹬了几下没上去", on, c)
        st("滑下来", c, l + 0.25)
        k.tail.to(on2, on2 + 0.4, 0.8).to(a + 1.6, a + 2.1, 1)
        k.arch.to(c, on2, 0)
        k.pup.to(on2, on2 + 0.4, 0)
        k.ex.to(c, c + 0.1, 0)
        k.ey.to(c, c + 0.1, 0)
        goalNow()
        key(.headU, a, [[0.3, 112], [0.7, 112], [1, 98], [1.9, 98], [2.2, 112]]).key(.headF, a, [[0.3, 78]]).key(.ex, a, [[0.05, 0], [0.13, -d * 10, out], [0.62, -d * 10], [0.74, 0]]).key(.gx, a, [[0.08, 0], [0.34, -d * 20], [0.62, -d * 20], [0.9, 0]]).ears(a - 0.3, [[0.1, 0.6, out], [0.5, 0.15], [1.2, 0.1], [2.2, 0]])
        sulk(a, 0.72, 3)
        st("舔两口", a, a + 2.3)
        t = a + 2.3
        goalNow()
        return self
    }
    // 蹲好了又没跳：直起来，换只脚，看看别处。deck 本来想跳去哪，省略就是没有别处
    @discardableResult func balk(_ to: Deck? = nil) -> Plan {
        let deck = to ?? self.deck
        let k = tr
        let d = dir
        let x = k.x.end
        let dy = deck.y - self.deck.y
        sight(dy)
        coil(-10 * sign(dy))
        let a = t
        k.hC.to(a, a + 0.4, 262).to(a + 0.4, a + 0.8, 256)
        k.hP.to(a + 0.04, a + 0.5, 262)
        k.x.to(a, a + 0.5, x - d * 14).to(a + 0.6, a + 1.05, x)
        k.headU.to(a, a + 0.4, 116).to(a + 0.6, a + 1, 112)
        k.headF.to(a, a + 0.4, 74).to(a + 0.6, a + 1, 78)
        k.nod.to(a, a + 0.2, 0)
        k.tail.to(a, a + 0.6, 1)
        k.pup.to(a, a + 0.4, 0.3)
        k.lash.to(a + 0.05, a + 0.25, 0.5).to(a + 0.7, a + 1, 0)
        k.ex.to(a + 0.1, a + 0.18, -d * 9).to(a + 0.72, a + 0.8, d * 9).to(a + 1.1, a + 1.2, 0)
        k.gx.to(a + 0.14, a + 0.42, -d * 14).to(a + 0.7, a + 0.98, 0)
        blinkAt(a + 0.12)
        twitch(a + 0.2, 2, 0.5)
        let n = d < 0 ? "L" : "R"
        let f = d < 0 ? "R" : "L"
        step(Foot(f + "H"), a + 0.28, a + 0.5, lastStep(Foot(f + "H")).q + P2(d * 26, 0), 24)
        step(Foot(n + "H"), a + 0.5, a + 0.72, lastStep(Foot(n + "H")).q + P2(d * 18, 0), 24)
        step(Foot(f + "F"), a + 0.74, a + 0.94, lastStep(Foot(f + "F")).q - P2(d * 16, 0), 22)
        step(Foot(n + "F"), a + 0.92, a + 1.1, lastStep(Foot(n + "F")).q - P2(d * 8, 0), 22)
        st("又没跳", a, a + 1.15)
        t = a + 1.15
        return self
    }
    // 去到面的一头，站在离沿 far 的地方，脸朝外（back：背朝外）。没有尽头的面就在原地
    @discardableResult func brink(_ side: Double?, _ back: Bool = false, _ far: Double = 220) -> Plan {
        let s = deck
        if s.x1 - s.x0 > 100000 {
            return self
        }
        let d = or(side, dir)
        let keep = mod
        mod = nil
        stroll(Ask(x: d < 0 ? s.x0 + far : s.x1 - far, face: back ? -d : d))
        goalNow()
        mod = keep
        return self
    }
    // 胸口到面前这一头还有多远；没有尽头时给个平常的距离
    @discardableResult func ahead() -> Double {
        let s = deck
        let g = goal!
        let e = dir < 0 ? s.x0 : s.x1
        let B = dir * (e - g.x) - 148 * cos(0.3)
        return B < 400 ? B : 60
    }
    // 在沿上往下看：头探出去，左右看一看
    @discardableResult func lookDown(_ q: Ask = Ask()) -> Plan {
        if goal.pose == "stand" {
            brink(q.side)
        }
        let a = t
        let d = dir
        let g = goal!
        let up = g.pose == "stand"
        let D = 2.6
        if up {
            key(.hC, a, [[0.08, g.hC], [0.55, 192], [D - 0.6, 190], [D, g.hC]]).key(.headU, a, [[0.06, 112], [0.55, 4], [D - 0.6, 6], [D, 112]]).key(.headF, a, [[0.06, 78], [0.55, 122], [D - 0.6, 122], [D, 78]]).key(.tail, a, [[0.5, 1.2], [D - 0.5, 1.2], [D + 0.1, 1]])
        } else {
            key(.hdy, a, [[0.1, 6, out], [0.5, -34], [D - 0.5, -34], [D, 0]]).key(.hdx, a, [[0.1, 0], [0.55, 40], [D - 0.5, 40], [D, 0]]).key(.tailF, a, [[0.5, 1], [D, 1], [D + 0.7, 0]])
        }
        key(.nod, a, [[0.3, 1], [D - 0.4, 1], [D, 0]]).key(.ey, a, [[0.07, 11, out], [D - 0.5, 11], [D - 0.3, 0]]).key(.ex, a, [[0.07, d * 8, out], [0.95, d * 8], [1.03, -d * 4], [1.6, -d * 4], [1.68, d * 9], [D - 0.4, d * 9], [D - 0.2, 0]]).key(.roll, a, [[0.5, 0], [0.95, 6], [1.6, -5], [D, 0]]).key(.pup, a, [[0.3, 0.7], [D - 0.5, 0.6], [D, 0]]).key(.tip, a, [[0.4, 0], [0.8, 0.8], [D - 0.4, 0.7], [D, 0]])
        tw(a, 1, 1, 0.5)
        bl(a, D - 0.45)
        return done("往下看", a, D)
    }
    // 从台沿探下头来看你：先把下巴搁到沿上，再往前滑一点，歪着看你一会儿，慢慢缩回去。hold 看多久
    @discardableResult func peerDown(_ q: Ask = Ask()) -> Plan {
        overhang("brim", q)
        let a = t
        let d = dir
        let g = goal!
        let t0 = 1.15
        let t1 = t0 + clamp(or(q.hold, 1.6), 0.6, 8)
        let E = t1 + 1
        func P(_ n: Ch, _ v: Double) {
            key(n, a, [[0.12, g[n]], [t0, g[n] + v], [t1, g[n] + v], [E, g[n]]])
        }
        P(.hdy, -4)
        P(.hdx, 15)
        P(.roll, 16)
        // 下巴不离开沿，往前滑一点，歪过来
        key(.ey, a, [[0.1, 9, out], [0.6, 9], [0.8, 0]]).key(.ex, a, [[0.1, d * 7, out], [0.6, d * 7], [0.8, 0]]).key(.pup, a, [[t0, 0.5], [t1, 0.4], [E, 0]]).key(.whisk, a, [[t0, 0.4], [t1, 0.3], [E, 0]]).ears(a, [[0.3, 0.25], [t0, -0.2], [t1, -0.15], [t1 + 0.4, 0.2], [E, 0]]).key(.tip, a, [[t0, 0], [t0 + 0.3, 0.8], [t1, 0.6], [E, 0]])
        see(a + 0.62 / (mod?.v ?? 1), t1 - 0.3)
        return done("从沿上探头看你", a, E + 0.1)
    }
    // 伸爪去拨下面经过的东西：扒着沿，近侧前爪伸到沿外往下捞两下
    @discardableResult func dabDown(_ q: Ask = Ask()) -> Plan {
        if goal.pose == "stand" {
            brink(q.side)
        }
        let a = t
        let d = dir
        let g = goal!
        let up = g.pose == "stand"
        let X = clamp(ahead() + (up ? 58 : 104), 110, 205)
        let sh = (up ? 176 : g.hC) - 34
        let low = -clamp(sqrt(max(0, 236 * 236 - X * X)) - sh + 46, 20, 110)
        let D = 2.3
        if up {
            key(.hC, a, [[0.05, g.hC], [0.5, 176], [1.7, 176], [D, g.hC]]).key(.headU, a, [[0.05, 112], [0.5, 26], [1.7, 26], [D, 112]]).key(.headF, a, [[0.05, 78], [0.5, 112], [1.7, 112], [D, 78]]).key(.x, a, [[0.1, g.x], [0.5, g.x + d * 14], [1.7, g.x + d * 14], [D, g.x]]).key(.tail, a, [[0.4, 1.3], [1.8, 1.3], [D + 0.1, 1]])
        } else {
            key(.tailF, a, [[0.4, 1], [1.9, 1], [D + 0.3, 0]])
        }
        let h = up ? "n" : "f"
        frame(h, 0)
        // 趴着时远侧爪本来就搭在沿外，用它捞，近侧爪留在台上撑着
        key(Ch(h + "0"), a, [[0.2, 0], [0.48, 1], [1.72, 1], [D - 0.05, 0]]).key(Ch(h + "x"), a, [[0.02, 90], [0.5, X - 8], [0.78, X + 22, inn], [0.92, X - 30, out], [1.12, X], [1.36, X + 26, inn], [1.5, X - 34, out], [1.75, X - 10], [D - 0.1, 80]]).key(Ch(h + "y"), a, [[0.02, 36], [0.42, 30], [0.78, low, inn], [0.92, low + 22, out], [1.12, low + 74], [1.36, low - 4, inn], [1.5, low + 26, out], [1.75, 26], [D - 0.1, 34]]).key(Ch(h + "r"), a, [[0.4, 10], [0.78, -40], [0.94, 4], [1.12, -10], [1.36, -44], [1.52, 6], [D - 0.1, 0]])
        key(.hdy, a, [[0.5, up ? 0 : -26], [0.78, up ? -14 : -36], [1, up ? 0 : -26], [1.36, up ? -14 : -36], [1.8, 0]]).key(.hdx, a, [[0.5, up ? 0 : 26], [1.6, up ? 6 : 28], [2.1, 0]]).key(.nod, a, [[0.3, 0.9], [1.7, 0.9], [2.1, 0]]).key(.ey, a, [[0.07, 11, out], [1.7, 11], [1.9, 0]]).key(.ex, a, [[0.07, d * 9, out], [1.7, d * 9], [1.9, 0]]).key(.pup, a, [[0.25, 1], [1.7, 0.9], [2.2, 0]]).key(.roll, a, [[0.5, -5], [1.4, 5], [2.1, 0]]).key(.lash, a, [[0.4, 0], [0.7, 0.4], [1.7, 0.4], [2.1, 0]])
        return done("伸爪捞下面", a, D)
    }
    // 立起来轮流扒：后脚不动，身子竖起，两只前爪搭在竖着的面上，一下一下往下拉。at 是那个面的世界 x。样子都在 RAKE 里：磨爪慢而沉；扒门矮一点、快，扒完爪子还搭着，回头看你叫一声（call 停多久）
    @discardableResult func rake(_ q: Ask, _ how: String) -> Plan {
        let o = RAKE[how]!
        let a = t
        let d = dir
        let g = goal!
        let N = o.N, n = Double(N)
        let B = o.B
        let lean = o.lean
        let top = o.top
        let low = o.low
        let up = o.up
        let call = o.call
        let P = clamp(q.at == nil ? 230 : d * (q.at! - g.x) - 40, 150, 250)
        let T0 = 0.72
        let T1 = T0 + n * B
        let E = T1 + call
        let X = P + 6
        func pull(_ i: Double) -> Double {
            return T0 + i * B
        }
        let V = (mod?.v ?? 1)
        var chest: [[Double]] = [[0.16, 236], [0.62, up]]
        for i in 0..<N { chest.append([pull(Double(i)) + B * 0.6, up - (i % 2 != 0 ? 6 : 16)]) }
        chest += [[T1 + 0.02, up - 8], [E + 0.02, up - 8], [E + 0.5, 238], [E + 0.85, g.hC]]
        self.lean(a, [[0.12, 0], [0.6, lean], [E, lean], [E + 0.62, 0]]).key(.hC, a, chest).key(.hP, a, [[0.16, 236], [0.6, o.hP], [E, o.hP - 4], [E + 0.7, g.hP]]).key(.headU, a, [[0.6, 122], [E, 120], [E + 0.7, 112]]).key(.headF, a, [[0.6, -26], [E, -26], [E + 0.7, 78]])
        for (n, f) in [("n", 0.0), ("f", 1.0)] {
            var x: [[Double]] = [[0.02, 90], [0.58, X - 26], [0.7, X, inn]]
            var y: [[Double]] = [[0.02, 70], [0.56, top + 12 - 40 * f, out], [0.7, top - 40 * f]]
            var r: [[Double]] = [[0.4, 40], [0.7, 62]]
            for i in stride(from: 0, to: N, by: 1) {
                let t = pull(Double(i))
                if Double(i % 2) == f {
                    x.append([t + B * 0.15, X]); x.append([t + B * 0.85, X - 6])
                    y.append([t + B * 0.15, top]); y.append([t + B * 0.9, low, inn])
                    r.append([t + B * 0.9, 34])
                } else {
                    x.append([t + B * 0.4, X - 34]); x.append([t + B * 0.9, X])
                    y.append([t + B * 0.15, y[y.count - 1][1]]); y.append([t + B * 0.85, top + 6, out])
                    r.append([t + B * 0.8, 66])
                }
            }
            x.append([E, x[x.count - 1][1]]); y.append([E, y[y.count - 1][1]]); r.append([E, r[r.count - 1][1]])
            frame(n, 0)
            key(Ch(n + "0"), a, [[0.14 + 0.05 * f, 0], [0.46 + 0.05 * f, 1], [E + 0.1 + 0.08 * f, 1], [E + 0.5 + 0.08 * f, 0]]).key(Ch(n + "x"), a, x + [[E + 0.5, 70]]).key(Ch(n + "y"), a, y + [[E + 0.16, lerp(low, top, 0.27)], [E + 0.5, 40]]).key(Ch(n + "r"), a, r + [[E + 0.45, 0]])
        }
        var sway: [[Double]] = [], tilt: [[Double]] = []
        for i in stride(from: 0, to: N, by: 1) {
            sway.append([pull(Double(i)) + B * 0.6, i % 2 != 0 ? 6 : -6])
            tilt.append([pull(Double(i)) + B * 0.6, i % 2 != 0 ? 7 : -7])
        }
        key(.hdx, a, (sway + [[T1 + 0.4, 0]])).key(.roll, a, ([[0.6, 0]] + tilt + [[T1 + 0.4, 0]])).key(.ey, a, [[0.08, -9, out], [T0, -8], [T1, -4], [T1 + 0.2, 0]]).key(.ex, a, [[0.08, d * 8, out], [T1, d * 8], [T1 + 0.2, 0]]).key(.squint, a, [[T0, 0], [T0 + 0.4, o.squint], [T1, o.squint * 0.9], [T1 + 0.4, 0]]).key(.tail, a, [[0.5, 0.7], [E, 0.7], [E + 0.8, 1]]).key(.tip, a, [[0.6, 0], [1, 0.7], [E, 0.7], [E + 0.4, 0]])
        bites = (0..<N).map { i in Bite(id: q.id, part: "paw", t: a + (pull(Double(i)) + B * 0.15) / V) }
        if call != 0 {
            see(a + (T1 - 0.1) / V, (call + 0.35) / V)
            cry(a + (T1 + 0.16) / V, q.with { $0.style = "long" })
        }
        ears(a, [[0.2, -0.2], [T0, o.ear], [T1, o.ear], [T1 + 0.2, call != 0 ? -0.25 : o.ear * 0.7], [E + 0.5, 0]])
        return done(o.label, a, E + 0.9)
    }
}
