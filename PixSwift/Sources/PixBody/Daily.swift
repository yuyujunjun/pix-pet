// 玩球、洗脸、日常小动作。从 anim/daily.js 搬来。球的位置由外面给，这里只按它的位置出爪，并用真实的爪子位置上报接触。
import Foundation
/// 球半径、球所在的纵深（近侧前爪那条线）
enum BALL { static let R = 50.0, BZ = 72.0 }
/// 扑的本事（世界单位，一个身长约 450）：dist 身体中心到球的距离；grab 落地时胸口到球；hop 身体前移；clear 最近和最远那一跳的最高点；up、down 最多往上、往下扑多高；hold 按住多久
enum POUNCE { static let dist = [130.0, 1340.0], grab = 200.0, hop = [70.0, 1030.0], clear = [72.0, 170.0], up = 300.0, down = 470.0, hold = [0.36, 0.58] }
extension Plan {
    // 盯住滚过来的球
    func watch(_ a: Double, _ d: Double) {
        let s = dir
        prick(a, 0.7)
        key(.ex, a, [[0.09, s * 11, out], [d, s * 11]]).key(.ey, a, [[0.09, 4, out], [d * 0.8, 9], [d, 9]]).key(.gx, a, [[0.12, 0], [0.4, s * 14], [d, s * 14]])
    }
    // 坐着拨：先轻点一下，球一动吓得缩手，再伸长身子狠狠一拨
    @discardableResult func playSit(_ ball: Double) -> Plan {
        let a = t
        let d = dir
        let g = goal!
        watch(a, 3.7)
        let j = clamp(d * (ball - g.x) - (88 * cos(0.3) + 282), -45, 60)
        wantBall = WantBall(a: a, hits: [[0, 0.16], [2.3, 1, 680]])
        // j：球停得近一点远一点，身子跟着调
        key(.hdy, a, [[0.5, -8], [0.95, -22], [1.6, -26], [1.74, -30], [1.95, 6, out], [2.4, -30], [2.62, -34], [2.78, -20], [3.3, 6], [4, 0]]).key(.hdx, a, [[0.5, 6], [1.5, 16], [1.74, 18], [1.95, -14, out], [2.5, 22], [3.2, 10], [4, 0]]).key(.roll, a, [[0.6, -5], [1.5, 5], [2.2, -5], [2.7, 3], [3.5, 0]])
        lean(a, [[0.8, 0], [1.4, 26 + j], [1.75, 28 + j], [1.98, 4, out], [2.5, 54 + j], [2.76, 72 + j], [2.95, 70 + j], [3.7, 0]]).key(.hC, a, [[0.8, g.hC], [1.4, 274], [1.75, 268], [1.98, 296, out], [2.5, 252], [2.76, 236], [3, 244], [3.7, g.hC]])
        frame("n", 0)
        key(.n0, a, [[0.95, 0], [1.25, 1], [3.05, 1], [3.55, 0]])
        key(.nx, a, [[0.02, 90], [1.35, 118], [1.58, 112], [1.72, 190, inn], [1.95, 92, out], [2.35, 104], [2.6, 78], [2.76, 236, inn], [2.94, 240, out], [3.3, 110]]).key(.ny, a, [[0.02, 90], [1.35, 158], [1.46, 146], [1.58, 160], [1.72, 62, inn], [1.95, 196, out], [2.35, 138], [2.6, 144], [2.74, 56, inn], [2.9, 92, out], [3.3, 100]]).key(.nr, a, [[0.02, 0], [1.35, 24], [1.72, -8], [1.95, 40], [2.6, 34], [2.74, -6], [2.9, 22], [3.4, 0]])
        ears(a, [[1.72, 0], [1.88, 0.7, out], [2.2, 0.1], [2.6, 0.35], [3.2, 0]])
        key(.blink, a, [[1.76, 0], [1.84, 1], [1.96, 0]]).key(.tailF, a, [[0.7, 0], [1.2, 1], [3.6, 1], [4.3, 0]]).key(.lash, a, [[1.2, 0.35], [2.4, 0.8], [2.9, 0.5], [3.6, 0]])
        return done("坐着拨球", a, 4.4)
    }
    /// 四脚站着、身子压得低低的，还没蓄力（蓄足了胯比这还低）
    func crouched(_ T: Double) -> Bool { goal.pose == "stand" && down01(T) + at(.sit, T) < 0.01 && at(.hC, T) < 200 && at(.hP, T) > 178 && abs(tr.hC.rate(T)) < 150 }
    /// 蓄足了，一蹬就走
    func coiled(_ T: Double) -> Bool { goal.pose == "stand" && at(.hC, T) < 160 && at(.hP, T) <= 178 }
    /// 压低了盯着，T 秒。做完还低着：接着扑就从这里蹬出去；没有下文，过一会儿自己站起来
    @discardableResult func lurk(_ name: String, _ a: Double, _ T: Double, _ q: Ask) -> Plan {
        let g = goal!, e = T + 0.5
        if q.at != nil { gaze(a, q, [[0.1, 0], [0.45, 1, out], [e, 1], [e + 0.5, 0]]) }
        done(name, a, T)
        let b = t + 0.5
        tr.x.to(b, b + 0.8, g.x)
        for n in ZERO + [.hC, .hP, .headU, .headF, .tail] where abs(tr[n].end - g[n]) > 1e-6 { tr[n].to(b, b + 0.8, g[n]) }
        return self
    }
    /// 在身后的，先转过来
    func facing(_ q: Ask) { if let x = q.at, dir * (x - goal.x) < -40, goal.pose == "stand", nook == nil { wheel(0.7, 0.45); goalNow() } }
    /// 眼睛和头对着它，它动就跟着
    func gaze(_ a: Double, _ q: Ask, _ list: [[Double]]) { stareAt(a, q, list, list[1][0]); tail4(a, q, list, list[1][0]) }
    /// 蓄势：盯住、压低，后脚左右倒重心，屁股扭两三下（k 越大扭得越开，每回长短不一），停一小拍。已经压低了的，直接从扭屁股开始。太近就先低着身子退开
    @discardableResult func wind(_ q: Ask, _ min: Double, _ to: Double, _ k: Double) -> Plan {
        let s = at(.hC, t) < 200 ? 0.5 : 0.0, x = goal.x
        if s > 0 { for n in [Ch.hC, .hP, .headU, .headF, .tail] { tr[n].hold(t) } } // 本来就低着，不先站起来
        if s > 0 && at(.x, t) != x { let d = dir; if let p = q.at, d * (p - x) >= min || nook != nil { tr.x.hold(t) } }
        backOff(q, min, to)
        let a = t, d = dir, g = goal!, x0 = tr.x.end
        let W = 0.8 + 0.33 * (1.6 + 1.5 * rnd()), C = W + 0.3 // W 扭到什么时候
        func q_(_ n: Ch, _ l: [[Double]]) { key(n, a, l.filter { $0[0] > s + 0.02 }.map { [$0[0] - s] + $0[1...] }) }
        prick(a, 0.7)
        gaze(a, q, [[0.1, 0], [0.4, 1, out], [C - s, 1]])
        let up = clamp(((q.h ?? 50) - 150) / 350)
        q_(.hC, [[0.5, 150], [W, 142], [C - 0.12, 132]])
        q_(.hP, [[0.55, 214], [W, 208], [C - 0.12, 166]])
        q_(.headU, [[0.5, 72 + 14 * up], [C - 0.12, 64 + 24 * up]])
        q_(.headF, [[0.55, 100], [C - 0.12, 90]])
        q_(.x, [[0.5, x0 - d * 16], [0.8, x0 - d * 36], [W, x0 - d * 40], [C - 0.12, clamp(x0 - d * 58, wall[0], wall[1])]])
        q_(.rump, [[0.58, 0], [0.76, 3.4 * k], [W, 3.6 * k], [W + 0.13, 0]])
        q_(.hdy, [[0.5, 0], [C - 0.12, -6]])
        q_(.tail, [[0.5, 0.42], [C, 0.42]])
        q_(.lash, [[0.7, 0], [0.9, 0.5], [W, 0.5], [C, 0]])
        q_(.pup, [[0.3, 0.3], [0.9, 1]])
        for e in [Ch.flatA, .flatB] { q_(e, [[0.55, -0.2], [0.85, 0.35], [C, 0.6]]) }
        let feet = d < 0 ? [Foot.RH, .LH] : [Foot.LH, .RH]
        for n in 0..<Int((W - 0.5) / 0.17) { let f = feet[n % 2], b = a + 0.6 + Double(n) * 0.17 - s; step(f, b, b + 0.14, g.feet[f]!, 20 * k) } // 后脚原地倒着踩
        return done("压低蓄势", a, C - s)
    }
    // 扑，分两段。第一段：蓄势，随时可以取消
    @discardableResult func playPounce(_ q: Ask, _ k: Double = 1) -> Plan {
        wind(q, 388, 412, k)
        more = More(do: "strike", miss: "whiff", x: q.at!)
        return self
    }
    // 第二段：蹬出去的这一刻落点就定了（身体按球的速度算好：x、deck、clear 见 fly，at 球那时在哪），空中不再改。两只前爪一前一后，远侧的撑地、近侧的按住球：从伸出去到收回来都在最前面，胸压下去，胯跟着沉，后脚收到身下；揉一揉、低头闻或者咬一口，再拨出去
    @discardableResult func strike(_ q: Ask) -> Plan {
        let k = tr
        let d = dir
        let b = t
        let qx = q.x!, ball = q.at!
        var o = q
        o.hold = 1
        o.fore = (ball - qx) * d - 122
        fly(o)
        let j = jumps[jumps.count - 1]
        let on = j.b
        let H = POUNCE.hold[0] + (POUNCE.hold[1] - POUNCE.hold[0]) * rnd()
        let e = on + H
        let kind = Int(rnd() * 3)
        func X(_ t: Double) -> Double {
            return d * (ball - pose(t).chest[0])
        }
        func Q(_ c: Ch, _ l: [[Double]]) { // 从落地那一刻数
            for (i, z) in l.enumerated() { k[c].to(max(0, on + (i > 0 ? l[i - 1][0] : 0)), on + z[0], z[1], z.easing) }
        }
        wantBall = WantBall(a: b, hits: [[0, 0], [e - b + 0.17, 0.8, 300]], free: on + 0.22, pin: [on - 0.02, e])
        // 身子：落地一压、弹回一点，之后一直在动
        Q(.hC, [[0.1, 128], [0.28, 164, out], [H, 150], [H + 0.34, 178], [H + 0.95, 256]])
        Q(.hP, [[0.2, 156], [0.4, 188, out], [H + 0.1, 180], [H + 0.9, 262]])
        Q(.headU, [[0.12, 144], [0.3, 138, out], [H, 134], [H + 0.4, 116], [H + 0.9, 112]])
        Q(.headF, [[0.2, 58], [H + 0.3, 56], [H + 0.9, 78]])
        Q(.x, [[H, qx], [H + 0.24, qx - d * 12], [H + 0.8, qx]])
        let dips: [[[Double]]] = [[[0.42, -12], [H + 0.1, 0]], [[0.36, -14], [0.44, -4], [H, -14], [H + 0.16, 0]], [[0.4, 10], [H + 0.1, 4]]]
        Q(.hdy, [[0.12, 0], [0.26, 8]] + dips[kind] + [[H + 0.9, 0]])
        Q(.roll, [[0.2, -6], [0.4, kind == 1 ? -9 : 4], [H + 0.1, 0]])
        Q(.nod, [[0.12, 0.5], [H, 0.5], [H + 0.4, 0]])
        Q(.nose, kind != 0 ? [[0.2, 0]] : [[0.28, 0], [0.34, 1], [H, 1], [H + 0.1, 0]])
        Q(.tail, [[0.3, 0.85], [H + 0.9, 1]])
        Q(.tip, [[0.1, 0], [0.25, 1], [H + 0.2, 0.9], [H + 0.7, 0]])
        Q(.lash, [[0.15, 0], [0.3, 0.25], [H + 0.3, 0.25], [H + 0.6, 0]])
        Q(.pup, [[0.2, 0.8], [H + 0.4, 0.4], [H + 0.9, 0]])
        for e in [Ch.flatA, .flatB] {
            Q(e, [[0.12, 0.3], [0.35, -0.15], [H + 0.8, 0]])
        }
        Q(.ey, [[0.1, 9], [H + 0.3, 8], [H + 0.8, 0]])
        Q(.ex, [[0.1, d * 9], [H + 0.8, d * 9], [H + 0.95, 0]])
        Q(.gx, [[0.2, d * 6], [H + 0.3, d * 14], [H + 0.95, 0]])
        // 按球的爪子：位置跟着球，不跟着胸口
        t = b
        frame("n", 0)
        var nx = [[0.02, 80], [on - b - 0.15, X(on) - 34]]
        var ny = [[0.02, 60], [on - b - 0.15, 142]]
        var nr = [[on - b - 0.15, 26]]
        do {
            var t = on
            while t < e + 0.01 {
                defer { t += 0.04 }
                let u = t - on
                let w = max(0, sin((u - 0.16) * 21)) * (u > 0.16 && u < H - 0.04 ? 1 : 0)
                nx.append([t - b, X(t) + 4 - 9 * w, lin])
                ny.append([t - b, 105 + 5 * w - 3 * sin(PI * clamp(u / 0.16)), lin])
                nr.append([t - b, -6 + 10 * w, lin])
            }
        }
        let E = e - b
        let x1 = X(e)
        key(.nx, b, nx + [[E + 0.1, x1 - 46], [E + 0.18, x1 - 104], [E + 0.29, x1 - 30, inn], [E + 0.56, 70]]).key(.ny, b, ny + [[E + 0.1, 116], [E + 0.19, 72], [E + 0.28, 56, inn], [E + 0.56, 50]]).key(.nr, b, nr + [[E + 0.12, 30], [E + 0.28, -6], [E + 0.5, 0]]).key(.n0, b, [[on - b - 0.3, 0], [on - b - 0.06, 1], [E + 0.34, 1], [E + 0.62, 0]])
        do {
            let f = Foot((d < 0 ? "R" : "L") + "F")
            let h = home(f, e + 3)
            step(f, e + 0.66, e + 0.88, h, 24)
        }
        goalNow()
        goal.x = qx
        st("按住球", on, e)
        st("拨出去", e, e + 0.95)
        t = e + 0.95
        moveTill = t
        return self
    }
    // 没成，低头舔两口胸毛，像没这回事。从 a 起第 t 秒低头，舔 n 下
    @discardableResult func sulk(_ a: Double, _ t: Double, _ n: Int) -> Plan {
        let g = (0..<n).map { i in t + 0.28 + Double(i) * 0.34 }
        let e = g[n - 1] + 0.25
        return key(.tongue, a, g.flatMap { u in [[u, 0], [u + 0.08, 1.2], [u + 0.17, 1.2], [u + 0.25, 0]] }).key(.hdy, a, ([[t, 0], [t + 0.26, -45]] + g.flatMap { u in [[u + 0.06, -51], [u + 0.24, -31]] } + [[e + 0.32, 0]])).key(.hdx, a, [[t, 0], [t + 0.26, -23], [e - 0.03, -23], [e + 0.32, 0]]).key(.blink, a, [[t + 0.14, 0], [t + 0.28, 1], [e - 0.07, 1], [e + 0.12, 0]])
    }
    // 扑了个空：前腿撑住刹停，愣一下，抬头左右找；没找着，低头舔两口胸毛
    @discardableResult func whiff() -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let x = g.x
        key(.hC, a, [[0.22, 196], [0.5, 188], [0.95, g.hC]]).key(.hP, a, [[0.26, 186], [0.6, 196], [1.1, g.hP]]).key(.x, a, [[0.24, x + d * 20, out], [0.7, x + d * 14], [1.2, x]]).key(.headU, a, [[0.2, 58], [0.55, 60], [0.95, 120], [1.9, 118], [2.2, 96], [3.2, 112]]).key(.headF, a, [[0.2, 106], [0.95, 74], [3.2, 78]])
        key(.ey, a, [[0.08, 10, out], [0.6, 10], [0.68, 0], [2, 0], [2.1, 8], [2.9, 8], [3.1, 0]]).key(.ex, a, [[0.08, d * 8, out], [0.36, -d * 6], [0.6, d * 8], [0.7, d * 11], [1.2, d * 11], [1.28, -d * 11], [1.8, -d * 11], [2, 0]]).key(.gx, a, [[0.65, 0], [0.95, d * 20], [1.2, d * 20], [1.5, -d * 22], [1.85, -d * 22], [2.2, 0]]).key(.pup, a, [[0.6, 0.7], [1.8, 0.5], [2.2, 0]])
        sulk(a, 2, 2).key(.roll, a, [[0.95, 5], [1.5, -5], [2, 0]]).key(.tail, a, [[0.3, 0.8], [1.4, 1]]).key(.tip, a, [[0.5, 0], [0.8, 0.8], [1.8, 0.6], [2.2, 0]])
        tw(a, 0.7, 2, 0.6)
        bl(a, 1.24)
        return done("扑空，抬头找", a, 3.3)
    }
    // 埋伏：贴着遮挡物压低不动，只有头、眼、尾尖在动。rim 是前面那样东西露出来多高：给了就只让眼睛和耳朵高过它。停多久由 hold 定，做完仍然趴低着，接扑最顺
    @discardableResult func ambush(_ q: Ask = Ask()) -> Plan {
        facing(q)
        let a = t
        let d = dir
        let g = goal!
        let T = clamp(or(q.hold, 4), 1.5, 12)
        let s = q.at == nil ? 1 : or(sign(q.at! - g.x) * d, 1)
        let c = 148.0
        let u = truthy(q.rim) ? clamp(q.rim! + 34 - c, 24, 150) : 62.0
        key(.hC, a, [[0.55, c], [T, c - 4]]).key(.hP, a, [[0.6, 190], [T, 186]]).key(.headU, a, [[0.5, u - 14], [0.85, u], [T, u]]).key(.headF, a, [[0.55, 96], [T, 98]]).key(.x, a, [[0.6, g.x - d * 18], [T, g.x - d * 22]]).key(.tail, a, [[0.6, 0.3], [T, 0.3]])
        var y = [[0.55, 0]]
        var x = [[0.3, s * d * 9]]
        var r = [[0.6, 0]]
        var t0 = [[0.8, 0]]
        do {
            var t = 1.0
            var i = 0
            while t < T - 0.3 {
                defer { t += 0.85; i += 1 }
                y.append([t + 0.3, i % 2 != 0 ? -6 : 7])
                r.append([t + 0.4, i % 2 != 0 ? 3 : -4])
                x.append([t, s * d * (i % 3 == 2 ? 5 : 11)])
                t0.append([t, i % 2 != 0 ? 0.3 : 1]); t0.append([t + 0.4, i % 2 != 0 ? 0.9 : 0.2])
            }
        }
        key(.hdy, a, y).key(.roll, a, r).key(.tip, a, t0).key(.pup, a, [[0.6, 0.9]])
        if q.at == nil { key(.ex, a, x).key(.ey, a, [[0.2, 4]]).key(.gx, a, [[0.5, s * d * 10]]) }
        ears(a, [[0.1, 0.4, out], [0.4, -0.25]])
        bl(a, T * 0.55)
        return lurk("埋伏", a, T, q)
    }
    // 抱球蹬腿，分两段。第一段：趴着盯住，远侧爪先抬高、再伸到它上方，不碰到它。伸爪前按它此刻在哪重新瞄，够不着就再挪一步
    @discardableResult func kickBall(_ ball: Double) -> Plan {
        let a = t
        let bx = dir * (ball - goal.x) - 148 * cos(0.3)
        watch(a, 1.4)
        key(.pup, a, [[0.4, 1]]).key(.hdy, a, [[0.26, 52]]).key(.hdx, a, [[0.5, 16]])
        frame("f", 0)
        key(.f0, a, [[0.05, 0], [0.35, 1]]).key(.fx, a, [[0.02, bx - 108], [0.2, bx - 84], [0.5, bx + 50]]).key(.fy, a, [[0.02, 56], [0.26, 154], [0.5, 156]])
        more = More(do: "hugBall", grab: 0.52)
        return done("盯住", a, 0.5)
    }
    // 第二段：一把搂住，翻过身抱在怀里，后爪连蹬，最后一脚蹬飞。a 比真正的时刻早半秒，时间从第一段开头数起
    @discardableResult func hugBall(_ q: Ask) -> Plan {
        let ball = q.x!
        let a = t - 0.5
        func K(_ n: Ch, _ l: [[Double]]) {
            key(n, a + 0.5, l.map { [$0[0] - 0.5] + $0[1...] })
        }
        let d = dir
        let g = goal!
        let bx = d * (ball - g.x) - 148 * cos(0.3)
        K(.pup, [[4, 1], [4.6, 0]])
        wantBall = WantBall(a: a, hits: [[0, 1]], carry: [a + 1.02, a + 4.3], free: a + 1.02, launch: [-d * 860, 0], empty: "lost", open: a + 3.74)
        // open：张开爪子的时刻，之后球自己落下，落地才算交还
        K(.hdy, [[0.95, 52], [1.25, 0], [4.2, 0]])
        K(.hdx, [[1, 24], [1.4, 0]])
        frame("n", 0)
        K(.n0, [[0.5, 0], [0.8, 1], [1.12, 1], [1.4, 0]])
        K(.nx, [[0.52, bx - 116], [0.8, bx - 74], [1, bx - 22], [1.3, bx - 90]])
        K(.ny, [[0.52, 56], [0.8, 138], [1, 124], [1.3, 124]])
        K(.f0, [[1.12, 1], [1.4, 0]])
        K(.fx, [[0.8, bx + 50], [1, bx + 34], [1.3, bx - 20]])
        K(.fy, [[0.8, 154], [1, 126], [1.3, 126]])
        for f in [Foot.LF, .RF] {
            step(f, a + 2.2, a + 2.5, refFoot(f, g.x, -d, g.z), 0)
        }
        // 仰着的时候把落脚处挪回平常趴着的地方
        K(.flop, [[1.03, 0], [1.98, 1.05], [2.15, 1], [4.05, 1], [5.2, 0]])
        K(.hug, [[1.02, 0], [1.5, 1], [3.7, 1], [3.95, 0]])
        K(.tailF, [[1, 0], [1.4, 1], [5.1, 1], [5.6, 0]])
        K(.lash, [[1.5, 0], [1.9, 0.6], [3.7, 0.6], [4.1, 0]])
        var kk = [[1.95, 0]]
        var rl = [[1.95, 0]]
        let N = 9
        for i in 0..<N {
            let t = 1.95 + Double(i) * 0.19
            kk.append([t + 0.09, 1, out]); kk.append([t + 0.19, i == N - 1 ? 0.1 : 0.12])
            rl.append([t + 0.09, 5]); rl.append([t + 0.19, -3])
        }
        kk.append([3.66, -0.25]); kk.append([3.76, 1.15, out]); kk.append([4.05, 0])
        rl.append([3.76, 12]); rl.append([4.2, 0])
        K(.kick, kk)
        K(.roll, rl)
        for e in [Ch.flatA, .flatB] {
            K(e, [[1.9, 0], [2.1, 0.55], [3.7, 0.55], [4, 0]])
        }
        K(.ex, [[1.2, d * 11], [1.6, -d * 6], [3.7, -d * 6], [3.95, -d * 11], [5.2, -d * 11], [5.4, 0]])
        K(.ey, [[1.2, 9], [1.6, -8], [3.8, -8], [4.1, 9], [5.2, 9], [5.4, 0]])
        K(.mad, [[2, 0], [2.2, 0.35], [3.6, 0.35], [3.8, 0]])
        return done("抱球蹬腿", a, 5.6)
    }
    // 搂了个空：不翻，爪子放下，趴着看它往哪去
    @discardableResult func lost() -> Plan {
        let a = t
        let d = dir
        watch(a, 1.5)
        for p in ["n", "f"] {
            key(Ch(p + "0"), a, [[0.1, at(Ch(p + "0"), a)], [0.45, 0]])
        }
        key(.hdy, a, [[0.3, 4], [1.6, 0]]).key(.hdx, a, [[0.3, 6], [1.6, 0]]).key(.ex, a, [[0.12, d * 11], [1.4, d * 11], [1.6, 0]]).key(.pup, a, [[0.5, 0.6], [1.6, 0]]).key(.tip, a, [[0.3, 0], [0.6, 0.8], [1.2, 0.5], [1.6, 0]])
        tw(a, 0.5, 2, 0.6)
        bl(a, 1.1)
        return done("没搂着，看着它", a, 1.7)
    }
    // 洗脸。side n 近侧爪洗近侧耳朵，f 远侧爪洗远侧耳朵。舔爪 → 绕到耳后 → 擦过耳朵、眼睛、脸颊回到嘴边
    @discardableResult func wash(_ side: String = "n") -> Plan {
        let a = t
        let s = side == "n" ? -1.0 : 1.0
        let p = side
        let v2 = side == "f"
        let ear = side == "n" ? Ch.flatB : .flatA
        var x: [[Double]] = []
        var y: [[Double]] = []
        var r: [[Double]] = []
        var hy = [[0.5, -34]]
        var rl = [[0.5, -5 * s]]
        var tg: [[Double]] = []
        var fl: [[Double]] = []
        var sq = [[0.35, 1]]
        func at(_ t: Double, _ X: Double, _ Y: Double, _ D: Double) {
            x.append([t, s * X + (s > 0 && Y < -90 ? 38 : 0)])
            y.append([t, Y])
            r.append([t, 90 - s * D])
        }
        var t = 0.5
        at(0.01, 20, -150, 0)
        at(0.5, 24, -112, 0)
        func lick(_ n: Int) {
            for _ in 0..<n {
                tg.append([t + 0.05, 0]); tg.append([t + 0.13, 1]); tg.append([t + 0.24, 1]); tg.append([t + 0.32, 0])
                at(t + 0.1, 24, -120, 0)
                at(t + 0.3, 24, -98, 0)
                hy.append([t + 0.1, -30]); hy.append([t + 0.3, -44])
                t += 0.34
            }
        }
        func wipe(_ big: Bool) {
            let T = t
            at(T + 0.22, big ? 128 : 112, -46, 26)
            at(T + 0.46, big ? 152 : 132, big ? 78 : 34, 34)
            hy.append([T + 0.46, big ? -78 : -58])
            rl.append([T + 0.1, -5 * s]); rl.append([T + 0.46, (big ? -19 : -13) * s])
            if big {
                at(T + 0.6, 112, 96, 6)
                fl.append([T + 0.44, 0]); fl.append([T + 0.6, 1.35]); fl.append([T + 0.76, 0.9]); fl.append([T + 0.92, 0])
            }
            at(T + 0.78, 86, 16, -14)
            at(T + 0.98, 52, -62, -16)
            at(T + 1.12, 24, -108, 0)
            hy.append([T + 0.8, -56]); hy.append([T + 1.12, -34])
            rl.append([T + 0.8, -11 * s]); rl.append([T + 1.12, -5 * s])
            t = T + 1.14
        }
        if v2 {
            lick(2)
            wipe(false)
            wipe(true)
            lick(1)
            wipe(true)
        } else {
            lick(3)
            wipe(true)
            lick(2)
            wipe(true)
        }
        lick(1)
        let e = t
        at(e + 0.4, 30, -170, 0)
        hy.append([e + 0.2, -20]); hy.append([e + 0.5, 0])
        rl.append([e + 0.4, 0])
        sq.append([e + 0.1, 1]); sq.append([e + 0.3, 0])
        frame(p, 1)
        key(Ch(p + "x"), a, x).key(Ch(p + "y"), a, y).key(Ch(p + "r"), a, r).key(Ch(p + "0"), a, [[0.08, 0], [0.42, 1], [e + 0.06, 1], [e + 0.5, 0]])
        key(.hdy, a, hy).key(.roll, a, rl).key(.tongue, a, tg).key(ear, a, fl).key(.hC, a, [[0.5, goal.hC - 8], [e, goal.hC - 8], [e + 0.5, goal.hC]])
        key(.blink, a, sq)
        see(a + e + 0.55, 0.9)
        return done(side == "n" ? "洗脸·近侧爪" : "洗脸·远侧爪", a, e + 1.5)
    }
    // 打哈欠：先皱鼻眯眼，仰头张大嘴，合上后舔一下嘴
    @discardableResult func yawnAct() -> Plan {
        let a = t
        key(.hdy, a, [[0.3, -14], [0.85, 26], [1.4, 24], [1.7, -8], [2.4, 0]]).key(.roll, a, [[0.3, 2], [0.9, -9], [1.4, -10], [1.8, 0]]).key(.yawn, a, [[0.28, 0], [0.8, 1], [1.35, 1], [1.6, 0]]).key(.blink, a, [[0.25, 0], [0.55, 1], [1.62, 1], [1.95, 0]])
        ears(a, [[0.3, 0.15], [0.85, 0.85], [1.4, 0.8], [1.75, 0]])
        key(.tongue, a, [[1.72, 0], [1.82, 0.8], [1.98, 0.8], [2.08, 0]])
        return done("打哈欠", a, 2.5)
    }
    // 伸后腿：重心前移，近侧后腿向后抬直、抖两下再放下
    @discardableResult func legStretch() -> Plan {
        let a = t
        let g = goal!
        let d = dir
        frame("k", 0)
        key(.x, a, [[0.1, g.x], [0.6, g.x + d * 34], [1.8, g.x + d * 34], [2.4, g.x]]).key(.hC, a, [[0.6, g.hC - 26], [1.8, g.hC - 22], [2.4, g.hC]]).key(.hP, a, [[0.6, g.hP + 6], [1.8, g.hP + 8], [2.4, g.hP]]).key(.hdy, a, [[0.6, 16], [1.6, 20], [2.3, 0]]).key(.tail, a, [[0.6, 1.5], [1.8, 1.6], [2.5, 1]])
        key(.k0, a, [[0.35, 0], [0.75, 1], [1.75, 1], [2.25, 0]]).key(.kx, a, [[0.36, -30], [0.95, -238], [1.7, -244], [2.1, -60]]).key(.ky, a, [[0.36, 60], [0.95, 142], [1.12, 158], [1.2, 136], [1.28, 158], [1.36, 136], [1.44, 158], [1.7, 148], [2.1, 60]]).key(.kr, a, [[0.4, 0], [0.95, -48], [1.7, -48], [2.2, 0]])
        key(.happy, a, [[0.7, 0], [0.85, 1], [1.7, 1], [1.85, 0]]).key(.blink, a, [[0.7, 0], [0.85, 1], [1.7, 1], [1.9, 0]])
        return done("伸后腿", a, 2.6)
    }
    // 挠耳朵：歪头凑过去，近侧后腿抬到耳后快速挠
    @discardableResult func scratch() -> Plan {
        let a = t
        let g = goal!
        let n = 11
        let T = 0.085
        var y = [[0.02, -150], [0.62, 34]]
        var r = [[0.05, 0], [0.62, 74]]
        var f = [[0.5, 0]]
        var h = [[0.55, -92]]
        for i in 0..<n {
            let c = 0.62 + Double(i) * T
            let u = i % 2
            y.append([c + T, u != 0 ? 18 : 66])
            r.append([c + T, u != 0 ? 66 : 88])
            f.append([c + T, u != 0 ? 0.3 : 0.95])
            h.append([c + T, u != 0 ? -92 : -86])
        }
        let e = 0.62 + Double(n) * T
        y.append([e + 0.35, -150])
        r.append([e + 0.4, 0])
        f.append([e + 0.3, 0])
        h.append([e + 0.5, 0])
        let ear = Ch.flatB
        // 耳朵按朝左编号，B 是近侧
        frame("k", 1)
        key(.kx, a, [[0.02, -150], [0.6, -158], [e, -158], [e + 0.4, -150]]).key(.ky, a, y).key(.kr, a, r).key(.k0, a, [[0.15, 0], [0.58, 1], [e + 0.05, 1], [e + 0.5, 0]])
        key(.hdy, a, h).key(.hdx, a, [[0.55, -66], [e, -66], [e + 0.5, 0]]).key(.roll, a, [[0.55, 24], [e, 24], [e + 0.5, 0]]).key(ear, a, f).key(.happy, a, [[0.45, 0], [0.6, 1], [e, 1], [e + 0.15, 0]]).key(.blink, a, [[0.45, 0], [0.6, 1], [e, 1], [e + 0.2, 0]])
        key(.hC, a, [[0.55, g.hC - 14], [e, g.hC - 14], [e + 0.5, g.hC]]).key(.tailF, a, [[0.1, 0], [0.5, 1], [e, 1], [e + 0.7, 0]])
        return done("挠耳朵", a, e + 0.9)
    }
    // 发现自己的尾巴：尾梢一动，眼睛斜过去，压低头，跟着它左右看
    @discardableResult func tailWatch() -> Plan {
        let a = t
        let d = dir
        let up = goal.pose == "stand"
        if up {
            key(.tail, a, [[0.4, 0.8], [2.9, 0.8], [3.4, 1]])
        } else {
            key(.tailF, a, [[0.4, 1], [3, 1], [3.6, 0]])
        }
        key(.lash, a, [[0.3, 0], [0.6, 0.9], [1.1, 0.9], [1.3, 0.05], [1.7, 0.05], [1.95, 1], [2.7, 1], [3, 0]])
        key(.ex, a, [[0.55, 0], [0.63, -d * 11, out], [3, -d * 11], [3.15, 0]]).key(.ey, a, [[0.55, 0], [0.63, 5], [1.9, 6], [2, 1], [2.2, 8], [2.4, 1], [2.6, 8], [3, 0]]).key(.gx, a, [[0.62, 0], [0.95, -d * 22], [3, -d * 22], [3.4, 0]])
        key(.hdx, a, [[0.62, 0], [1, -26], [2.9, -30], [3.4, 0]]).key(.hdy, a, [[0.62, 4], [1, 0], [1.35, -30], [1.9, -34], [2.1, -22], [2.3, -34], [2.5, -22], [2.7, -32], [3.4, 0]]).key(.roll, a, [[0.7, 0], [1.1, 10], [2, 13], [2.2, 7], [2.45, 14], [2.9, 10], [3.4, 0]])
        key(.flatB, a, [[0.38, 0], [0.5, 0.9], [0.68, 0]])
        blinkAt(a + 1.45)
        return done("盯着自己的尾巴", a, 3.7)
    }
}
