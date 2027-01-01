// 皮克斯动作库。每个动作 = 在现有轨道上排关键帧，随时可用 take(T) 接手：保留当时的姿态和速度，再排新的。
// 坐标：头部位移 hdx 前、hdy 上；爪子 x 前、y 高（爪心）；全部是引擎的矢量单位。左右朝向自动镜像。
// 从 anim/acts.js 搬来；求姿势时抬爪子那段在 Pose.swift，姿势表在 Poses.swift
import Foundation
private let YAW = 0.3, C3 = cos(0.3)
private let ONE = Mod()
/// 强弱参数只缩放这些通道，爪子的落点、接触和闭眼不缩放
private let AMP: Set<Ch> = [.hdx, .hdy, .roll, .flatA, .flatB, .lash, .tip, .gx, .rump, .squint, .mad, .pup, .arch, .nose, .hC, .hP, .x, .cmp, .tail, .headU, .headF]
/// 爪子的位置和转角各是哪只爪的
private let HANDS: [Ch: String] = [.nx: "n", .ny: "n", .nr: "n", .fx: "f", .fy: "f", .fr: "f", .kx: "k", .ky: "k", .kr: "k"]
/// 爪子相对脸：搁在地上时在哪，抹到脸颊外侧时在哪
private let PAWS: [String: [P2]] = ["n": [P2(18, -192), P2(-52, -152)], "f": [P2(186, -186), P2(112, -156)]]
private func low(_ p: String) -> Bool { POSE.has(p) && POSE[p].w == 1 }
private func bedded(_ p: String) -> Bool { POSE.has(p) && POSE[p].bed }
extension Plan {
    // 一串关键帧：[相对秒, 值, 缓动]，每段从上一个时刻走到这个时刻
    @discardableResult func key(_ n: Ch, _ a: Double, _ list0: [[Double]]) -> Plan {
        var list = list0
        if let p = live, HANDS[n] == p { list = list.filter { $0[0] > 0.07 } }
        let m = mod ?? ONE, k = m.k, V = m.v, tk = tr[n]
        var b: Double? = nil
        if AMP.contains(n) && k != 1 { if base[n] == nil { base[n] = tk.end }; b = base[n] }
        list = tk.yielding(a, list)
        var q = a
        for z in list {
            let d = z[0] / V
            var v = z[1]
            if let b { v = b + (v - b) * k }
            if a + d > q + 1e-6 { tk.to(q, a + d, v, z.easing) }
            q = a + d
        }
        return self
    }
    // 叠加：在正在做的事上面加一层，不清掉原计划。list 是相对当时的增量，最后要回到 0
    @discardableResult func lay(_ n: Ch, _ a: Double, _ list: [[Double]]) -> Plan {
        let m = mod ?? ONE, k = m.k, V = m.v, tk = tr[n]
        let L = tk.ep.indices.filter { $0 == tk.ep.count - 1 || tk.ep[$0 + 1].t > a }, amp = AMP.contains(n) || n == .ex || n == .ey
        var q = a, z = 0.0
        for s in list {
            let b = a + s[0] / V, y = amp ? s[1] * k : s[1]
            if b > q + 1e-6 { for i in L { tk.ep[i].s.append(Track.Seg(a: q, b: b, dv: y - z, f: s.easing)) } }
            q = b
            z = y
        }
        return self
    }
    // 胸口往前够 dx，屁股不动（脊柱拉长），后脚就不会跟着滑
    @discardableResult func lean(_ a: Double, _ list: [[Double]]) -> Plan {
        let g = goal!
        key(.x, a, list.map { z in [z[0], g.x + dir * z[1] / 2] + z[2...] })
        return key(.cmp, a, list.map { z in [z[0], g.cmp - z[1] / 2 / C3] + z[2...] })
    }
    // 看向镜头外的你。眼先到、头再转正，不附带眨眼
    @discardableResult func see(_ a: Double, _ d: Double, _ snap: Double = 1) -> Plan {
        looks.append(Look(.look, a: a, e: a + d / (mod ?? ONE).v, nb: true, snap: snap))
        return self
    }
    @discardableResult func tw(_ a: Double, _ d: Double, _ j: Double = 2, _ k: Double = 1) -> Plan {
        return twitch(a + d / (mod ?? ONE).v, j, k)
    }
    @discardableResult func bl(_ a: Double, _ d: Double) -> Plan {
        return blinkAt(a + d / (mod ?? ONE).v)
    }
    // 选爪子的参考系（0 胸、1 头；后腿 2 从胯算，画在头前）。爪子还抬着时把当时的位置和速度换算过去，从原处接着动
    @discardableResult func frame(_ p: String, _ k: Double) -> Plan {
        let T = t, h = 1e-3, P = pose(T), i = Paw(rawValue: p)!.i, q = P.rep.paw[i], o = pose(T - h).rep.paw[i]
        func at2(_ w: PawAt) -> P2 { k == 1 ? w.head : w.chest }
        live = q != nil && q!.a > 0.003 ? p : nil
        let c = PAWCH[i] // 权重、x、y、r、k
        if live != nil, let q, abs(at(c[4], T) - k) > 0.01 {
            let v = at2(q), vel = o.map { (v - at2($0)) / h } ?? P2(0, 0)
            for j in 0..<2 { tr[c[1 + j]].ep.append(Track.Ep(t: T, v: v[j], vel: vel[j], d: 0.2)) }
        }
        if P.v[c[0]] > at(c[0], T) + 0.05 { // 半立着悬在胸前的爪子：从那儿接着动，不先收回去
            for j in 0..<4 { tr[c[j]].ep.append(Track.Ep(t: T, v: P.v[c[j]], d: 0.2)) }
        }
        tr[c[4]].ep.append(Track.Ep(t: T, v: k))
        return self
    }
    func isLow() -> Bool {
        return low(goal.pose)
    }
    // 趴下去几成，哪种趴法都算
    func down01(_ t: Double) -> Double {
        return max(at(.w, t), at(.lay, t))
    }
    // 身子离平常趴的地方多远：趴在台边、一头探出沿外的时候才不是 0
    func beyond(_ x: Double) -> Double {
        return abs(x - fit(x, dir, "low"))
    }
    // 建立姿势目标：根据胯的位置推出身体和四只脚该在哪
    @discardableResult func aim(_ pose: String) -> Goal {
        let g: Goal? = goal
        let d = dir
        let was = g?.pose ?? "sleep", S1 = POSE[pose]
        let q = Goal(S1, pose: pose, m: -d, z: depth(tr.z.end - (g != nil && bedded(was) ? POSE[was].dz ?? 0 : 0)) + (S1.bed ? S1.dz ?? 0 : 0))
        let pel = g?.pel ?? at(.x, t) - d * 148 * C3
        goal = q
        if let g, was == pose || (low(pose) && low(was)) {
            q.pel = pel
            q.x = g.x
            q.feet = g.feet
            return q
        }
        // 趴着换姿势，身子不挪
        if pose == "stand" {
            q.pel = pel - d * (was == "sit" ? 92 : g != nil && low(was) ? 30 : 0) // 坐下、趴下时往前挪了多少，站起来就挪回多少，来回多少趟都在原地
            q.x = q.pel + d * 148 * C3
        } else if pose == "sit" {
            q.pel = was == "stand" ? pel + d * 92 : pel
            q.x = q.pel + d * 88 * C3
        } else {
            q.pel = was == "stand" ? pel + d * 30 : pel
            q.x = q.pel + d * 148 * C3
        }
        if bedded(pose) || bedded(was) { // 还没有过目标时 was 是 sleep，不算
            q.pel = pel
            q.x = fit(pel + d * 148 * C3, d, berth(pose))
            q.pel += q.x - pel - d * 148 * C3
        } else {
            let x = fit(q.x, d, low(pose) ? "low" : pose)
            q.pel += x - q.x
            q.x = x
        }
        let near = d < 0 ? "L" : "R"
        let F = [d * C3, sin(YAW)]
        let S = [-d * sin(YAW), C3]
        for f in FEET {
            let front = f.front
            let l = f[0] == near ? 56.0 : -56.0
            if low(pose) || (pose == "sit" && !front) {
                var r = refFoot(f, low(pose) ? q.x : q.pel + d * 141, -d, q.z)
                if front, let line = toeline { r[0] = d * min(d * r[0], d * line) } // 面前有东西：前爪落在它跟前，不踢到它
                q.feet[f] = r
            } else {
                // 落胯前后脚先往前收半步
                let s = front ? S1.fore ?? ((pose == "sit" ? 88 : 148) + 14) : bedded(pose) ? -66 : -140
                // 爪子踩在面上，不踩空
                let std = P2(q.x + F[0] * s + S[0] * l, min(q.z + F[1] * s + S[1] * l, bedded(pose) ? (lip(deck) ?? 1e9) - 24 : 1e9))
                let bd = bedded(pose) || bedded(was)
                let o = (front || bd) && (bd || was == "stand" || was == "sit") ? g?.feet[f] : nil
                if let o, hypot(o[0] - std[0], o[1] - std[1]) < 45 { q.feet[f] = o } else { q.feet[f] = std } // 站坐之间前爪尽量不动
            }
        }
        return q
    }
    // 从 a 起用 D 秒走到目标姿势；已经在位的脚不动
    @discardableResult func poseTo(_ a: Double, _ D: Double, _ o: Ask = Ask()) -> Double {
        if bed() {
            return sinkTo(a)
        }
        if sunk(a) > 0.02 && !o.fly {
            return riseFrom(a)
        }
        let g = goal!
        let k = tr
        let d = dir
        func T(_ n: Ch, _ u: Double, _ w: Double, _ v: Double) {
            if abs(k[n].end - v) > 0.000001 {
                k[n].to(a + D * u, a + D * w, v)
            }
        }
        let up = g.pose == "stand"
        let lo = low(g.pose)
        let over = lo != (at(.w, a) > 0.5) && beyond(lo ? g.x : at(.x, a)) > 40
        let (r0, r1, c0, c1): (Double, Double, Double, Double) = up ? (0.25, 1, 0, 0.7) : lo ? over ? (0.3, 1, 0.2, 0.95) : (0, 0.75, 0.2, 1) : g.fromLow ? (0.1, 0.9, 0, 0.8) : (0.15, 0.95, 0.1, 0.9)
        // 台边：趴之前先站到位，起来时先撑起来再往回走
        // 起身前身先，趴下后身先
        T(.x, lo ? 0.05 : over ? 0.5 : 0.1, lo ? 0.5 : over ? 1 : 0.95, g.x)
        T(.z, 0, 0.9, g.z)
        let y = d < 0 ? PI - YAW : YAW
        T(.yawC, 0, 0.8, y)
        T(.yawP, 0, 0.8, y)
        T(.yawH, 0, 0.5, d < 0 ? PI : 0)
        T(.hC, c0, c1, g.hC)
        T(.hP, r0, r1, g.hP)
        T(.cmp, 0.1, 0.95, g.cmp)
        T(.headF, c0, c1, g.headF)
        T(.headU, c0, c1, g.headU)
        T(.w, over ? lo ? 0.5 : 0 : lo ? 0.2 : 0.05, over ? lo ? 1 : 0.5 : lo ? 1 : 0.85, g.w)
        T(.sit, lo ? 0.2 : 0.15, lo ? 1 : 0.9, g.sit)
        T(.h, 0, lo ? 0.8 : 0.5, g.h)
        T(.tail, 0, 1, g.tail)
        T(.tuck, truthy(g.tuck) ? 0.3 : 0, truthy(g.tuck) ? 1 : lo ? 0.7 : 0.45, g.tuck)
        for n in LAID {
            T(n, over && lo ? 0.5 : 0, over && !lo ? 0.5 : 1, g[n])
        }
        if o.fly {
            for n in ([Ch.lay, .turnC, .turnP, .arch, .wag] + OVER) {
                T(n, 0, 0.45, 0)
            }
        }
        // 一下子弹起来，不一拍一拍地起
        if !o.keepEyes {
            T(.blink, truthy(g.blink) ? 0.3 : 0, truthy(g.blink) ? 1 : 0.35, g.blink)
        }
        let near = d < 0 ? "L" : "R"
        let far = d < 0 ? "R" : "L"
        let ord = lo ? [Foot(near + "H"), Foot(far + "H"), Foot(near + "F"), Foot(far + "F")] : [Foot(far + "F"), Foot(near + "F"), Foot(far + "H"), Foot(near + "H")]
        let mv: [Foot] = o.fly ? [] : ord.filter { f in let q = lastStep(f).q, r = g.feet[f]!; return hypot(q[0] - r[0], q[1] - r[1]) > 6 }
        let u = min(0.3, D * 0.3)
        // 四只脚自己腾空
        for (n, f) in mv.enumerated() {
            let s = a + D * 0.08 + Double(n) * max(0.02, (D * 0.9 - u) / Double(max(1, mv.count)))
            stepSafe(f, s, u, g.feet[f]!, 30)
        }
        return a + D
    }
    // 换姿势
    @discardableResult func go(_ pose: String, _ D0: Double? = nil) -> Plan {
        let bed = POSE[pose].bed
        let off = self.bed() || sunk(max(t, moveTill ?? 0)) > 0.02
        if goal.pose == pose && (bed || !off) {
            return self
        }
        // 起到一半被打断，嘴上是站着、身子还趴着：接着起
        if goal.pose != "stand" && (bed ? !off : off && pose != "stand") {
            go("stand")
        }
        // 立体地趴着的，去哪都先起来；要那样趴，先站着
        let was = goal.pose
        let mod = self.mod
        self.mod = nil
        if bed || off && pose == "stand" {
            if off {
                let d = dir
                cutAt(t, true)
                dir = d
                moveTill = t
            }
            // 趴到几成就从几成接，后面没做完的不做了
            t = max(t, moveTill ?? 0)
            let a = t
            aim(pose)
            let e = poseTo(a, lerp(0.5, 1.1, clamp((256 - at(.hC, a)) / 110)))
            if !bed {
                tr.tailF.to(a, a + 0.3, 0)
            }
            st(bed ? "趴到台边" : "起身站好", a, e)
            t = e
            moveTill = e
            self.mod = mod
            return self
        }
        t = max(t, min(moveTill ?? 0, t + 1.6))
        let a = t
        let g = aim(pose)
        let lo = low(pose)
        let wl = low(was)
        g.fromLow = wl
        let D = or(D0, wl && lo ? 1 : lo || wl ? 1.5 + (beyond(wl ? at(.x, a) : g.x) > 40 ? 0.7 : 0) : 1.15)
        if lo && !wl {
            refs.append(Ref(t: a, x: g.x, z: g.z, m: g.m))
        }
        let woke = POSE[was].blink > 0.9 && POSE[pose].blink == 0
        if woke {
            key(.blink, a, [[D * 0.2, 0.5], [D * 0.34, 0.85], [D * 0.62, 0]])
            twitch(a + 0.06, 2, 0.7)
            for p in ["n", "f"] {
                if at(Ch(p + "0"), a) > 0.5 && at(Ch(p + "k"), a) > 0.5 {
                    letDown(p, a, D * 0.62)
                }
            }
        }
        // 醒来：耳朵先动，眼皮睁一半又合一下，再睁开
        if was == "stand" {
            key(.tailF, a, [[0.02, 1], [D * 0.62, 1], [D * 1.05, g[.tailF]]])
        } else if pose == "stand" {
            key(.tailF, a, [[D * 0.4, 1], [D * 0.95, 1], [D, 0]])
        }
        // 尾巴先放平再卷过来，不在半空变细
        let e = poseTo(a, D, Ask(keepEyes: woke))
        if !(wl && lo) {
            key(.hdy, a, [[D * 0.25, -14], [D * 0.7, g[.hdy] + 8], [D, g[.hdy]]])
            if pose != "sleep" && was != "sleep" && pose != "flat" && was != "flat" {
                blinkAt(a + D * 0.3)
            }
        }
        // 先低头再动
        st(["stand": "起身站好", "sit": "坐下", "lie": "趴下", "loaf": "揣手", "sleep": "入睡", "flat": "瘫下去"][pose] ?? "", a, e)
        moveTill = e
        t = e
        self.mod = mod
        return self
    }
    // 耳朵立刻一抖，从当前值起，不跳
    @discardableResult func prick(_ a: Double, _ k: Double = 0.7) -> Plan {
        ears(a, [[0.08, k, out], [0.24, 0]])
        return self
    }
    @discardableResult func done(_ name: String, _ a: Double, _ d: Double) -> Plan {
        let d = d / (mod ?? ONE).v
        st(name, a, a + d)
        t = a + d
        return self
    }
    // ===== 点击回应 =====
    // 摸头：先被手压低并闭眼，再顶上来左右蹭，尾巴竖起
    @discardableResult func pet(_ T: Double, _ n: Int = 0) -> Plan {
        take(T)
        let s = n % 2 != 0 ? -1.0 : 1.0
        let up = goal.pose == "stand"
        let a = T
        let g = goal!
        key(.happy, a, [[0.11, 1, out], [2, 1], [2.15, 0]]).key(.blink, a, [[0.12, 1, out], [2, 1], [2.2, 0]])
        key(.hdy, a, [[0.14, -34, out], [0.42, 20], [0.75, 4], [1.05, 20], [1.4, 4], [1.7, 16], [2.3, 0]])
        key(.hdx, a, [[0.14, -6], [0.46, 26 * s], [0.95, -26 * s], [1.45, 26 * s], [2.2, 0]])
        key(.roll, a, [[0.14, 0], [0.46, -15 * s], [0.95, 14 * s], [1.45, -13 * s], [2.2, 0]])
        ears(a, [[0.12, 0.55, out], [1.8, 0.4], [2.2, 0]])
        if up {
            key(.tail, a, [[0.1, 1], [0.45, 1.75, out], [2, 1.7], [2.7, 1]])
            key(.hP, a, [[0.15, g.hP - 6], [0.55, g.hP + 22], [1.9, g.hP + 18], [2.5, g.hP]]).key(.hC, a, [[0.15, g.hC - 16], [0.5, g.hC + 6], [2.4, g.hC]]).key(.x, a, [[0.1, g.x], [0.5, g.x + dir * 16], [2.4, g.x]])
        } else {
            key(.tailF, a, [[0.45, 1], [2.1, 1], [2.8, 0]]).key(.lash, a, [[0.45, 0.5], [2, 0.5], [2.4, 0]])
        }
        see(a + 2.15 / (mod ?? ONE).v, 0.8)
        return done("被摸头", a, 3)
    }
    // 揣着手的先把手拿出来
    @discardableResult func unfold(_ D: Double = 0.4) -> Plan {
        if goal.pose == "loaf" {
            aim("lie")
            poseTo(t, D)
        }
        return self
    }
    // 被叫：耳朵先动，抬头看你，抬起近侧前爪挥两下
    @discardableResult func hail(_ T: Double) -> Plan {
        take(T)
        unfold()
        let a = T
        let lo = isLow()
        let g = goal!
        let st = g.pose == "stand"
        let y0 = lo ? 286.0 : st ? 330.0 : 372.0
        prick(a, 0.8)
        see(a, 2.4)
        // 先把重心往后让，头跟着后仰歪一点，给胳膊腾出地方；肘弯在胸前，小臂竖着，左右招两下
        key(.hdy, a, [[0.16, 26, out], [0.5, 20], [2.1, 20], [2.6, 0]]).key(.hdx, a, [[0.3, -44], [2, -44], [2.5, 0]]).key(.roll, a, [[0.35, 0], [0.75, -9], [2, -9], [2.4, 0]])
        frame("n", 0)
        let wave = [0.68, 0.92, 1.18, 1.42].enumerated().map { (t: $1, s: $0 % 2 == 0 ? 1.0 : -1.0) }
        key(.nx, a, [[0.01, 90], [0.44, 150, out]] + wave.map { [$0.t, 162 + 28 * $0.s] } + [[1.75, 150], [2.2, 90]])
        key(.ny, a, [[0.01, 90], [0.44, y0, out]] + wave.map { [$0.t, y0 - 8 - 10 * $0.s] } + [[1.75, y0 - 20], [2.2, 90]])
        key(.nr, a, [[0.12, 0], [0.44, 92]] + wave.map { [$0.t, 88 - 20 * $0.s] } + [[1.75, 84], [2.2, 0]])
        key(.n0, a, [[0.06, 0], [0.34, 1], [1.75, 1], [2.3, 0]]).key(.pad, a, [[0.2, 0], [0.36, 1], [1.7, 1], [1.9, 0]])
        if st {
            key(.x, a, [[0.06, g.x], [0.35, g.x - dir * 22], [1.8, g.x - dir * 22], [2.4, g.x]]).key(.tail, a, [[0.5, 1.4], [2, 1.4], [2.7, 1]])
        }
        return done("抬头看你，抬爪", a, 2.8)
    }
    // 不耐烦：耳朵压平、眯眼、缩头，尾巴猛甩；斜你一眼，然后仰头闭眼不理
    @discardableResult func annoyed(_ T: Double, _ o: Ask = Ask()) -> Plan {
        take(T)
        let a = T
        let up = goal.pose == "stand"
        let d = -or(o.side, -dir)
        // 扭向你手的反方向
        key(.pup, a, [[0.15, -0.8, out], [2.8, -0.8], [3.2, 0]])
        ears(a, [[0.13, 1.25, out], [2.7, 1.1], [3.4, 0]])
        key(.mad, a, [[0.13, 1, out], [2.9, 1], [3.3, 0]])
        key(.hdy, a, [[0.16, -30, out], [1.35, -26], [1.75, 26], [2.7, 24], [3.3, 0]]).key(.hdx, a, [[0.16, -20, out], [1.35, -18], [1.75, 20], [2.7, 18], [3.3, 0]]).key(.roll, a, [[0.2, 7], [1.35, 7], [1.75, 17 * d * -dir * -1], [2.7, 15 * d * dir], [3.3, 0]])
        key(.gx, a, [[0.5, 0], [0.72, d * 24], [2.8, d * 24], [3.2, 0]]).key(.ex, a, [[0.5, 0], [0.75, -d * 11], [1.3, -d * 11], [1.5, d * 9], [2.8, d * 9], [3, 0]])
        key(.blink, a, [[1.55, 0], [1.75, 1], [2.55, 1], [2.75, 0]])
        if up {
            key(.tail, a, [[0.25, 0.72, out], [2.9, 0.72], [3.5, 1]])
        } else {
            key(.tailF, a, [[0.25, 1, out], [2.9, 1], [3.5, 0]])
        }
        key(.lash, a, [[0.22, 1.15, out], [2.6, 1.05], [3.2, 0]])
        return done("不耐烦", a, 3.6)
    }
    // 做梦：闭着眼，爪尖一阵一阵地抽，像在梦里小跑，胡须、耳尖跟着抖。什么睡姿就是什么睡姿，身子不动
    @discardableResult func dream(_ q: Ask) -> Plan {
        take(t)
        let a = t
        let T = clamp(or(q.hold, 5), 2, 20)
        var jig: [[Double]] = []
        var tip: [[Double]] = []
        do {
            var t = 0.4
            var i = 0
            while t < T - 0.9 {
                defer { i += 1 }
                let D = min([0.7, 1.3, 0.4][i % 3] + 0.3 * rnd(), T - 0.5 - t)
                jig.append([t, 0]); jig.append([t + 0.16, 0.75 + 0.25 * Double(i % 2)]); jig.append([t + D - 0.2, 0.7]); jig.append([t + D, 0])
                tip.append([t, 0]); tip.append([t + 0.2, 0.5]); tip.append([t + D, 0])
                tw(a, t + 0.1, Double(i % 2), 0.5)
                tw(a, t + D * 0.6, Double(1 - i % 2), 0.4)
                t += D + 0.35 + 0.4 * rnd()
            }
        }
        key(.jig, a, jig)
        if !truthy(goal.ring) {
            key(.tip, a, tip)
        }
        return done("做梦", a, T)
    }
    // 睡着被碰：耳朵猛抖两下，头迷糊地抬起一点，歪一下，再埋回去。眼睛始终闭着，什么睡姿就回到什么睡姿
    @discardableResult func nudge(_ T: Double) -> Plan {
        take(T)
        let a = T
        let g = goal!
        func from(_ n: Ch, _ l: [[Double]]) {
            key(n, a, l.map { z in [z[0], g[n] + z[1]] + z[2...] })
        }
        from(.flatB, [[0.09, 1.15, out], [0.2, -0.15], [0.31, 1.1], [0.43, -0.1], [0.55, 0.6], [0.7, 0.1], [1.5, 0.1], [1.62, 0.9], [1.8, 0]])
        from(.flatA, [[0.16, 0], [0.27, 0.9], [0.4, -0.1], [0.52, 0.7], [0.68, 0]])
        from(.h, [[0.12, 0.1, out], [0.5, 0.3], [1.05, 0.27], [1.9, 0]])
        from(.roll, [[0.32, 0], [0.6, -9], [1.1, -6], [1.9, 3], [2.3, 0]])
        from(.hdx, [[0.32, 0], [0.6, 14], [1.1, 10], [1.9, -6], [2.3, 0]])
        key(.nose, a, [[0.7, 0], [0.78, 1], [1.3, 1], [1.4, 0]])
        return done("睡着被碰·抬一下又埋回去", a, 2.4)
    }
    // 搭在脸上的爪子放下来：先离开脸，再放回地上。s 快慢，1 是睡梦里慢慢放
    @discardableResult func letDown(_ p: String, _ a: Double, _ s: Double = 1) -> Plan {
        func at(_ n: String) -> Double {
            return self.at(Ch(p + n), a)
        }
        let G = PAWS[p]!
        key(Ch(p + "x"), a, [[0.3 * s, at("x")], [0.95 * s, G[1][0]], [1.5 * s, G[0][0]]]).key(Ch(p + "y"), a, [[0.3 * s, at("y")], [0.95 * s, G[1][1]], [1.28 * s, G[0][1]]]).key(Ch(p + "r"), a, [[0.5 * s, at("r")], [1.25 * s, 0]])
        return key(Ch(p + "0"), a, [[1.25 * s, at("0")], [1.75 * s, 0]])
    }
    // 睡梦里换个睡姿，任意两种之间都是这一段：闭着眼先动动耳朵鼻子，要翻身的翻过去，爪子该抬的抬、该放的放，停在新的样子接着睡
    @discardableResult func turnOver(_ to: String? = nil) -> Plan {
        if bed() || to != nil && bedded(to!) {
            return to != nil ? go(to!) : done("接着睡", t, 0.3)
        }
        let a = t
        let was = goal.pose
        let L = ["side": ["back", "sleep", "back", "coverOne"], "back": ["side", "sleep", "side"]][was] ?? ["side", "back", "side", "coverOne"].filter { $0 != was } // 团成圆睡等过渡重画好再放回来
        let nx = to ?? L[Int(rnd() * Double(L.count))] // 指定了就不掷骰子
        if nx == was && LAID.allSatisfy({ abs(self.at($0, a) - POSE[was][$0]) < 0.02 }) {
            return done("接着睡", a, 0.3)
        }
        for n in LAID + [.tuck, .nx, .ny, .nr, .fx, .fy, .fr] {
            tr[n].cut(a, 0.2)
        }
        // 上一次换到一半的不做完，直接从眼下的样子去新的
        func at(_ n: Ch) -> Double {
            return self.at(n, a)
        }
        let f0 = at(.flop)
        let l0 = at(.limp)
        let h0 = at(.hug)
        let g = aim(nx)
        func e(_ n: Ch) -> Double {
            return g[n]
        }
        let u = e(.flop) - f0
        let over = abs(u) > 0.02
        let D = over ? 4.0 : 3.0
        let S = D - 0.4
        if over {
            key(.flop, a, [[0.6, f0], [1.2, f0 + u * 0.3], [1.6, f0 + u * 0.22], [3, f0 + u * 1.06], [3.4, f0 + u]]).key(.limp, a, [[1.5, l0], [2.5, l0 * 0.3], [3.5, e(.limp)]]).key(.hug, a, [[1.4, h0], [2.2, 0.55], [3.6, e(.hug)]]).key(.kick, a, [[1.7, 0], [2.2, 0.22], [2.8, -0.1], [3.5, 0]]).key(.tailF, a, [[0.6, at(.tailF)], [1.6, 1], [2.7, 1], [3.9, e(.tailF)]]).key(.tip, a, [[1.2, 0], [1.6, 0.7], [3, 0]])
        } else {
            for n in [Ch.limp, .hug, .tailF] {
                key(n, a, [[0.7, at(n)], [S, e(n)]])
            }
        }
        key(.h, a, [[0.5, at(.h)], [S, e(.h)]])
        // 头枕下去
        key(.ring, a, [[0.8, at(.ring)], [S, e(.ring)]]).key(.tuck, a, [[0.6, at(.tuck)], [S - 0.4, e(.tuck)]])
        let r0 = at(.roll)
        let y0 = at(.hdy)
        let m = D - 1.3
        key(.hdx, a, [[0.7, at(.hdx)], [S, e(.hdx)]]).key(.hdy, a, [[0.45, y0 + 9], [1.2, y0 + 3], [m, (y0 + e(.hdy)) / 2 + 6], [S, e(.hdy) - 5], [D, e(.hdy)]]).key(.roll, a, [[0.5, r0 - 4], [1.2, r0 + 5], [m, (r0 + e(.roll)) / 2 + 2], [S, e(.roll) - 5], [D, e(.roll)]]).key(.nose, a, [[0.3, 0], [0.36, 1], [0.8, 1], [0.9, 0]]).key(.flatA, a, [[0.6, at(.flatA)], [D - 0.8, e(.flatA)]]).key(.flatB, a, [[0.1, 0.8, out], [0.3, at(.flatB)], [D - 0.9, e(.flatB)], [D - 0.8, 0.6], [D - 0.55, e(.flatB)]]).key(.blink, a, at(.blink) > 0.6 ? [[0.1, 1]] : [[D * 0.4, 0], [D * 0.6, 0.6], [D * 0.7, 0.3], [S, 1]])
        // 爪子：在原地收紧，沿地面拉回来撑住肘，贴着脸颊抹上去，头低下来迎；要放下就原路放回去
        for p in ["n", "f"] {
            let up = e(Ch(p + "0")) > 0.5
            let had = at(Ch(p + "0")) > 0.05
            let s = (over ? 2.5 : 0.4 + at(.ring)) + (p == "f" ? 0.16 : 0)
            let g = PAWS[p]![0], c = PAWS[p]![1]
            // 先翻回来、先从圆里松开
            if !up && !had {
                continue
            }
            let X = e(Ch(p + "x"))
            let Y = e(Ch(p + "y"))
            let R = e(Ch(p + "r"))
            t = a
            if !had {
                frame(p, 1)
                key(Ch(p + "x"), a, [[0.02, g[0]]]).key(Ch(p + "y"), a, [[0.02, g[1]]]).key(Ch(p + "r"), a, [[0.02, 0]])
            }
            if up && had {
                key(Ch(p + "x"), a, [[S - 0.6, X]]).key(Ch(p + "y"), a, [[S - 0.6, Y]]).key(Ch(p + "r"), a, [[S - 0.6, R]]).key(Ch(p + "0"), a, [[0.5, 1]])
            } else if up {
                key(Ch(p + "0"), a, [[s - 0.25, 0], [s + 0.2, 1]]).key(Ch(p + "x"), a, [[s, g[0]], [s + 0.5, c[0]], [s + 1.05, X + 5], [s + 1.3, X - 4], [s + 1.5, X]]).key(Ch(p + "y"), a, [[s + 0.2, g[1]], [s + 0.5, c[1]], [s + 1.1, Y + 12], [s + 1.3, Y - 5], [s + 1.5, Y]]).key(Ch(p + "r"), a, [[s + 0.2, 0], [s + 0.85, R]])
            } else {
                letDown(p, a)
            }
        }
        t = a
        return done("睡梦里翻身", a, D)
    }
    // 真的醒了：耳朵一抖，眼皮打架两次，睁眼认人，打哈欠，两只前爪往前伸个趴着的懒腰，最后趴着看你
    @discardableResult func rouse(_ T: Double) -> Plan {
        take(T)
        aim("lie")
        let a = T
        let V = (mod ?? ONE).v
        poseTo(T, 0.6 / V, Ask(keepEyes: true))
        tr.blink.to(T + 0.19, T + 0.2, 1)
        key(.flatB, a, [[0.09, 1.1, out], [0.24, 0], [1.9, 0], [2.3, 0.8], [2.9, 0.8], [3.2, 0]]).key(.flatA, a, [[0.2, 0], [0.3, 0.8], [0.45, 0], [1.9, 0], [2.3, 0.8], [2.9, 0.8], [3.2, 0]])
        key(.blink, a, [[0.35, 1], [0.7, 0.45], [0.95, 0.9], [1.25, 0.15], [1.75, 0.1], [2.05, 1], [3.05, 1], [3.35, 0]]).key(.hdy, a, [[0.3, -20], [0.75, 6], [1, -6], [1.35, 10], [1.9, -4], [2.35, 34], [2.9, 32], [3.3, -26], [4.1, -30], [4.8, 0]])
        key(.yawn, a, [[1.85, 0], [2.35, 1], [2.85, 1], [3.1, 0]]).key(.roll, a, [[0.7, -7], [1.3, 3], [2.4, -8], [2.9, -8], [3.3, 0]]).key(.tongue, a, [[3.12, 0], [3.2, 0.8], [3.34, 0.8], [3.44, 0]])
        frame("n", 0)
        key(.nx, a, [[0.01, 90], [3.4, 232], [4.1, 250], [4.7, 100]]).key(.ny, a, [[0.01, 100], [3.2, 60], [3.5, 128], [4.1, 122], [4.5, 60]]).key(.n0, a, [[2.95, 0], [3.35, 1], [4.2, 1], [4.75, 0]]).key(.hdx, a, [[3, 0], [3.5, 26], [4.1, 30], [4.8, 0]]).key(.tailF, a, [[2.9, 0], [3.3, 1], [4.3, 1], [5, 0]]).key(.tip, a, [[3.2, 0], [3.5, 0.8], [4.1, 0.8], [4.3, 0]])
        see(a + 4.3 / V, 1.1)
        return done("醒了：哈欠，伸懒腰", a, 5.6)
    }
}
