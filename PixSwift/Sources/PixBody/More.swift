// 第二批动作：伸前身、舔身侧、蝴蝶、萤火虫、竖耳、看窗外、打盹、电量。从 anim/more.js 搬来
import Foundation
private let C3 = cos(0.3)
/// 一下一下地舔：头停在 (x, y) 歪 r 度，每下先低 h 再往上带，舌头伸 s。go 从 t 起舔 n 下，返回舔完的时刻
private struct Laps { let x: Double, y: Double, r: Double, h: Double, s: Double; var X: [[Double]], Y: [[Double]], R: [[Double]], T: [[Double]] = []
    init(_ x: Double, _ y: Double, _ r: Double, _ h: Double, _ s: Double) { (self.x, self.y, self.r, self.h, self.s) = (x, y, r, h, s); X = [[0.7, x]]; Y = [[0.7, y]]; R = [[0.7, r]] }
    mutating func go(_ t0: Double, _ n: Int) -> Double { var t = t0
        for _ in 0..<n {
            T += [[t, 0], [t + 0.1, s], [t + 0.3, s - 0.04], [t + 0.4, 0]]
            Y += [[t + 0.1, y - h], [t + 0.32, y + 0.9 * h], [t + 0.44, y - 0.3 * h]]
            X += [[t + 0.1, x - 6], [t + 0.32, x + 8], [t + 0.44, x]]
            R += [[t + 0.1, r - 4], [t + 0.32, r + 8], [t + 0.44, r]]
            t += 0.46 }
        return t } }
/// 按时刻排好，同一时刻的保持先后
private func byTime(_ l: [[Double]]) -> [[Double]] { l.enumerated().sorted { ($0.element[0], $0.offset) < ($1.element[0], $1.offset) }.map { $0.element } }
private let EYES: [Ch] = [.ex, .ey, .gx]
extension Plan {
    // 眼睛跟着一个会动的东西。眼先到，头晚 0.12 秒
    @discardableResult func follow(_ a: Double, _ t0: Double, _ t1: Double, _ pos: (Double) -> P2, _ h: P2, only: [Ch] = [.ex, .ey, .gx, .hdy], amp: Double = 1) -> Plan {
        var E: [Ch: [[Double]]] = [.ex: [], .ey: [], .gx: [], .hdy: []], t = t0
        while t <= t1 + 1e-6 {
            let q = pos(a + t), dx = q[0] - h[0], dy = q[1] - h[1], l = t + 0.12
            E[.ex]!.append([t, clamp(dx / 20, -11, 11), lin])
            E[.ey]!.append([t, clamp(dy / 12, -11, 10), lin])
            E[.gx]!.append([l, clamp(dx / 16, -24, 24), lin])
            E[.hdy]!.append([l, clamp(-dy * 0.13, -26, 34) * amp, lin])
            t += 0.1
        }
        for n in only { key(n, a, E[n]! + [[t1 + 0.6, 0]]) }
        return self
    }
    // 伸前身：前爪往前滑，胸贴地，屁股高高撅起，脚趾张开，再收回来
    @discardableResult func foreStretch() -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let near = d < 0 ? "L" : "R"
        let far = d < 0 ? "R" : "L"
        let f = g.feet
        func q(_ n: Foot, _ k: Double) -> P2 {
            return P2(f[n]![0] + d * k, f[n]![1])
        }
        step(Foot(near + "F"), a + 0.15, a + 0.5, q(Foot(near + "F"), 82), 26)
        step(Foot(far + "F"), a + 0.5, a + 0.85, q(Foot(far + "F"), 96), 26)
        key(.x, a, [[0.3, g.x], [1.35, g.x - d * 46], [2.6, g.x - d * 52], [3.5, g.x]]).key(.hC, a, [[0.4, g.hC - 12], [1.35, 158], [2.6, 152], [3.4, g.hC]]).key(.hP, a, [[0.4, g.hP], [1.35, 292], [2.6, 298], [3.4, g.hP]]).key(.arch, a, [[0.4, 0], [1.35, -32], [2.6, -36], [3.3, 0]]).key(.headF, a, [[0.4, 78], [1.35, 96], [2.6, 98], [3.4, 78]]).key(.headU, a, [[0.4, 112], [1.35, 92], [2.6, 88], [3.4, 112]])
        key(.tail, a, [[0.4, 1], [1.35, 1.75], [2.6, 1.85], [3.6, 1]]).key(.blink, a, [[0.9, 0], [1.25, 1], [2.65, 1], [2.95, 0]]).key(.happy, a, [[1.2, 0], [1.3, 1], [2.6, 1], [2.7, 0]]).key(.yawn, a, [[1.55, 0], [1.9, 0.7], [2.3, 0.7], [2.5, 0]]).key(.roll, a, [[1.4, 0], [1.9, -8], [2.4, -6], [3, 0]])
        ears(a, [[0.9, 0], [1.4, 0.7], [2.5, 0.7], [3, 0]])
        step(Foot(far + "F"), a + 2.72, a + 3.05, f[Foot(far + "F")]!, 26)
        step(Foot(near + "F"), a + 3.05, a + 3.38, f[Foot(near + "F")]!, 26)
        return done("伸前身的懒腰", a, 3.8)
    }
    // 舔身侧：头扭回去埋到胯边，一下一下往上舔，停下来看一眼再舔
    @discardableResult func lickSide() -> Plan {
        let a = t
        let g = goal!
        var o = Laps(-118, -62, -42, 20, 1.58)
        let t = o.go(0.8, 4)
        let p = t
        o.Y.append([t + 0.25, -40]); o.Y.append([t + 0.7, -40])
        o.X.append([t + 0.25, -120]); o.X.append([t + 0.7, -120])
        o.R.append([t + 0.25, -18]); o.R.append([t + 0.7, -18])
        let e = o.go(t + 1, 3)
        o.X.append([e + 0.7, 0])
        o.Y.append([e + 0.7, 0])
        o.R.append([e + 0.7, 0])
        key(.hdx, a, o.X).key(.hdy, a, o.Y).key(.roll, a, o.R).key(.tongue, a, o.T).key(.blink, a, [[0.3, 0], [0.65, 1], [p, 1], [p + 0.2, 0], [p + 0.75, 0], [p + 0.95, 1], [e, 1], [e + 0.3, 0]]).key(.ex, a, [[p, 0], [p + 0.15, dir * 9], [p + 0.75, dir * 9], [p + 0.9, 0]]).key(.hC, a, [[0.7, g.hC - 112], [e, g.hC - 112], [e + 0.7, g.hC]])
        key(.flatB, a, [[0.7, 0.3], [e, 0.3], [e + 0.5, 0]]).key(.tailF, a, [[0.5, 0], [0.9, 1], [e, 1], [e + 0.7, 0]])
        return done("舔身侧", a, e + 1)
    }
    // 抖毛：一股劲从头往尾巴跑。头先左右甩，耳朵、胡须慢半拍被带着走；头快停了身子才拧到最大，肩上一道鼓包往后跑；最后甩到尾巴，毛蓬一下落回去
    @discardableResult func shake() -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let H = 0.08
        func wave(_ t0: Double, _ n: Int, _ amp: Double, _ late: Double = 0) -> [[Double]] {
            return (0..<n).map { i in let s = sin(PI * (Double(i) + 0.8) / (Double(n) + 0.6)); return [t0 + late + Double(i) * H, (i % 2 != 0 ? -1 : 1) * amp * s] }
        }
        func end(_ l: [[Double]], _ t: Double) -> [[Double]] {
            return l + [[t, 0]]
        }
        key(.roll, a, end(([[0.12, -7]] + wave(0.2, 7, 25)), 0.86)).key(.hdx, a, end(wave(0.2, 7, 15), 0.86)).key(.gx, a, end(wave(0.2, 7, 17 * d), 0.86)).key(.hdy, a, [[0.12, -20], [0.3, -26], [0.68, -18], [0.9, 6], [1.1, 0]]).key(.whisk, a, end(wave(0.2, 7, 1, 0.05), 0.92))
        for (e, s) in [(Ch.flatA, d), (Ch.flatB, -d)] {
            key(e, a, end(([[0.12, 0.35]] + wave(0.2, 7, s * 0.62, 0.045).map { [$0[0], 0.42 + $0[1]] }), 0.98))
        }
        key(.blink, a, [[0.05, 0], [0.14, 1], [0.84, 1], [0.98, 0]]).key(.mad, a, [[0.12, 0], [0.2, 0.3], [0.7, 0.3], [0.85, 0]]).key(.arch, a, end(wave(0.36, 7, 15), 1.02)).key(.rump, a, [[0.34, 0], [0.56, 1.5], [0.82, 1.7], [1.02, 0]]).key(.rip, a, [[0.3, 0], [0.88, 1, lin], [0.89, 0]]).key(.puff, a, [[0.42, 0], [0.78, 0.38], [1.2, 0]])
        key(.hC, a, [[0.16, g.hC - 20], [0.7, g.hC - 16], [1.05, g.hC]]).key(.hP, a, [[0.3, g.hP], [0.55, g.hP - 14], [0.95, g.hP - 8], [1.2, g.hP]]).key(.tail, a, [[0.3, 0.8], [0.7, 1.1], [1.25, 1]]).key(.lash, a, [[0.55, 0], [0.74, 1], [1, 0.8], [1.2, 0]])
        return done("抖毛", a, 1.25)
    }
    // 打喷嚏：鼻子一痒，头慢慢仰起来、眼睛眯住、嘴张开一点；定住；猛一低头喷出去；愣住，眨两下眼。叠在手头的事上面
    @discardableResult func sneeze(_ T: Double) -> Double {
        lay(.hdy, T, [[0.36, 30, out], [0.5, 32], [0.57, -44, inn], [0.68, -38], [0.86, 9, out], [1, 5], [1.3, 0]]).lay(.hdx, T, [[0.36, -13], [0.5, -14], [0.57, 22, inn], [0.68, 18], [0.88, -4], [1.1, 0]]).lay(.roll, T, [[0.36, -7], [0.5, -7], [0.58, 5], [0.85, 0]]).lay(.squint, T, [[0.14, 0.2], [0.34, 0.4], [0.5, 0.4], [0.7, 0]]).lay(.nose, T, [[0.06, 0], [0.16, 0.9], [0.44, 0.9], [0.54, 0]])
        lay(.blink, T, [[0.1, 0], [0.34, 0.5], [0.5, 0.62], [0.56, 1], [0.74, 1], [0.82, 0, out], [1.02, 0], [1.08, 1], [1.16, 0], [1.22, 1], [1.32, 0]]).lay(.yawn, T, [[0.12, 0], [0.4, 0.26], [0.5, 0.3], [0.58, 0.48, inn], [0.7, 0]]).lay(.whisk, T, [[0.36, -0.5], [0.5, -0.6], [0.58, 1, inn], [0.9, 0]]).lay(.pup, T, [[0.7, 0], [0.82, 0.5], [1.3, 0]]).earsLay(T, [[0.34, 0.3], [0.5, 0.35], [0.58, 1, out], [0.82, -0.25], [1.35, 0]])
        let V = mod?.v ?? 1
        voice.append(Voice(kind: "sneeze", a: T + 0.5 / V, b: T + 0.68 / V, k: 1))
        return 1.4
    }
    // 闻完愣住：头抬一点，上唇掀起、嘴半张，眯着眼放空一会儿；舌头往上舔一下鼻子，眨眨眼回神。耳朵只往旁边松一点，不压，不皱眉，免得像生气
    @discardableResult func flehmen(_ T: Double) -> Double {
        lay(.hdy, T, [[0.1, -8], [0.34, 26, out], [1.5, 30], [1.72, 12], [2.2, 0]]).lay(.hdx, T, [[0.34, -10, out], [1.5, -12], [2.1, 0]]).lay(.roll, T, [[0.36, 7, out], [1.5, 9], [1.8, 0]]).lay(.sneer, T, [[0.12, 0], [0.36, 1, out], [1.48, 1], [1.62, 0]]).lay(.yawn, T, [[0.12, 0], [0.36, 0.5, out], [0.9, 0.56], [1.48, 0.52], [1.64, 0]])
        lay(.sad, T, [[0.14, 0], [0.4, 0.86], [1.5, 0.86], [1.8, 0]]).lay(.squint, T, [[0.14, 0], [0.4, 0.4], [1.5, 0.4], [1.8, 0]]).lay(.ey, T, [[0.3, -8], [1.5, -8], [1.7, 0]]).lay(.pup, T, [[0.4, 0.4], [1.5, 0.4], [2, 0]]).lay(.whisk, T, [[0.36, 0.6, out], [1.5, 0.6], [1.8, 0]]).earsLay(T, [[0.36, 0.22], [1.5, 0.25], [1.66, -0.2, out], [2.2, 0]])
        lay(.tongue, T, [[1.56, 0], [1.68, 1.5, out], [1.86, 1.3], [2, 0]]).lay(.lap, T, [[1.56, 0], [1.7, 0.8], [1.88, 1], [2, 1], [2.06, 0]]).lay(.blink, T, [[1.6, 0], [1.72, 0.9], [1.9, 0.9], [2, 0], [2.1, 0], [2.16, 1], [2.26, 0]])
        see(T + 0.1, 1.9)
        return 2.3
    }
    // 追尾巴：余光瞥见尾巴尖在动，愣一下；猛地回身去够，尾巴总在前头，连着急转身朝一个方向转两圈；扑倒把尾巴尖搂到嘴边啃两口；松开，没事一样坐好
    @discardableResult func chaseTail() -> Plan {
        let a = t
        let d = dir
        let V = mod?.v ?? 1
        let z = a + 0.8 / V
        let D = 0.62 / min(V, 1.08)
        // 再快脚就倒不过来了
        headTurn(a + 0.16, -d)
        key(.tip, a, [[0.05, 1.4, out], [0.8, 1.6]]).key(.pup, a, [[0.2, 0], [0.4, 1, out]]).ears(a, [[0.3, -0.35, out], [0.8, -0.3]])
        st("看见尾巴", a, z)
        t = z
        for i in 0..<4 {
            if i > 0 {
                t = max(z + Double(i) * D * 0.84, FEET.map { lastStep($0).b - D * 0.1 }.max()!)
            }
            wheel(D, 0.8, d * Double((i + 1) >> 1))
        }
        for c in [Ch.yawC, .yawP] {
            tr[c].unwind(d * 2)
        }
        key(.lash, a, [[0.6, 0], [1, 0.5], [(t - a) * V, 0.5], [(t - a) * V + 0.3, 0]])
        goalNow()
        go("donut", 0.8)
        let b = t
        let bites: [(Ch, [[Double]])] = [(Ch.yawn, [[0.02, 0], [0.12, 0.55, out], [0.24, 0.1, inn], [0.5, 0.1], [0.62, 0.55, out], [0.74, 0.1, inn], [1.1, 0]]), (Ch.hdy, [[0.12, -44, out], [0.24, -104, inn], [0.5, -98], [0.62, -44, out], [0.74, -104, inn], [1.1, -100]]), (Ch.roll, [[0.12, -14], [0.24, -4], [0.33, -20], [0.42, -4], [0.52, -14], [0.74, -2], [0.83, -20], [0.92, -4], [1.1, -11]]), (Ch.squint, [[0.14, 0], [0.24, 0.7], [0.5, 0.7], [0.6, 0], [0.74, 0.7], [1, 0.7], [1.1, 0]]), (Ch.blink, [[0.01, 0], [1.1, 0]])]
        for (n, l) in bites {
            key(n, b, l)
        }
        t = b + 1.1 / V
        st("啃尾巴", b, t)
        let c = t
        key(.pup, c, [[0.8, 0]]).key(.tip, c, [[0.5, 0]]).ears(c, [[0.5, 0]])
        return go("sit", 1.25)
    }
    // 舔大腿内侧：坐着把近侧后腿举过肩，低头舔几下；忽然停住，腿还举着，看着前面愣一会儿，再接着舔。腿是两节定长的骨头，从胯那里转上去
    @discardableResult func lickLeg() -> Plan {
        let a = t
        let g = goal!
        let d = dir
        var o = Laps(-62, -104, -30, 16, 1.5)
        let p = o.go(0.85, 3)
        let q = p + 1.15
        let e = o.go(q + 0.12, 2)
        var wag: [[Double]] = []
        do {
            var t = 0.85
            while t < e {
                defer { t += 0.23 }
                if t < p || t > q {
                    wag.append([t, 352.0 + (wag.count % 2 != 0 ? 4.0 : -4.0)])
                }
            }
        }
        // 舔的时候腿跟着一颤一颤
        o.X.append([p + 0.2, 8, out]); o.X.append([q - 0.3, 8]); o.X.append([q + 0.1, -62])
        o.Y.append([p + 0.2, 26, out]); o.Y.append([q - 0.3, 24]); o.Y.append([q + 0.1, -104])
        o.R.append([p + 0.2, 5, out]); o.R.append([q - 0.3, 5]); o.R.append([q + 0.1, -30])
        o.X = byTime(o.X) + [[e + 0.6, 0]]
        o.Y = byTime(o.Y) + [[e + 0.6, 0]]
        o.R = byTime(o.R) + [[e + 0.6, 0]]
        frame("k", 2)
        key(.k0, a, [[0.04, 0], [0.62, 1], [e + 0.08, 1], [e + 0.66, 0]]).key(.kx, a, [[0.02, 150], [0.3, 168], [0.68, -48, out], [e, -50], [e + 0.3, 150], [e + 0.66, 150]]).key(.ky, a, ([[0.02, 60], [0.3, 175], [0.68, 352, out]] + wag + [[e, 352], [e + 0.3, 180], [e + 0.66, 60]])).key(.kr, a, [[0.05, 0], [0.3, 50], [0.68, 106], [e, 106], [e + 0.6, 0]])
        key(.hdx, a, o.X).key(.hdy, a, o.Y).key(.roll, a, o.R).key(.tongue, a, byTime(o.T + [[p + 0.12, 0], [p + 0.2, 0.35], [q - 0.3, 0.35], [q - 0.2, 0]])).key(.blink, a, [[0.45, 0], [0.75, 1], [p, 1], [p + 0.12, 0, out], [q - 0.1, 0], [q + 0.1, 1], [e, 1], [e + 0.3, 0]])
        // 愣住时舌尖忘了收
        lean(a, [[0.6, -34], [e, -34], [e + 0.6, 0]]).key(.hC, a, [[0.6, g.hC - 34], [p, g.hC - 34], [p + 0.2, g.hC - 8, out], [q - 0.3, g.hC - 8], [q + 0.1, g.hC - 34], [e, g.hC - 34], [e + 0.6, g.hC]]).key(.tailF, a, [[0.2, 0], [0.7, 1], [e, 1], [e + 0.7, 0]])
        key(.pup, a, [[p, 0], [p + 0.2, 0.5], [q, 0]]).ears(a, [[0.6, 0.2], [p, 0.2], [p + 0.14, -0.35, out], [q - 0.1, -0.3], [q + 0.1, 0.2], [e, 0.2], [e + 0.5, 0]])
        return done("舔大腿", a, e + 0.8)
    }
    // 世界给的飞虫不一定有这些时刻：没有最近的一刻就自己找，够不着就不伸爪；没说何时走就看 6 秒
    private func cuesOf(_ b: Target, _ a: Double, _ h: P2) -> (r: Double, perch: [Double]?, land: [Double]?, end: Double) {
        let c = b.cues, z = c.gone ?? c.over ?? min(b.end - 0.7, a + 6)
        var r = c.reach
        if r == nil {
            var D = 1e9, t = a + 0.8
            while t < z - 0.8 {
                do { let q = b.pos(t), x = dir * (q[0] - h[0]), d = hypot(x - 230, q[1] - h[1])
                    if d < D { D = d; r = t }
                }
                t += 0.05
            }
            if D > 130 { r = nil }
        }
        func later(_ l: [Double]?) -> [Double]? { l != nil && l![0] > a ? l!.map { $0 - a } : nil }
        return (r == nil || r! < a + 0.7 ? 0 : r! - a, later(c.perch), later(c.land), max(1.5, z - a))
    }
    // 蝴蝶：盯着飞近，伸爪一够，它躲开落到头顶；他一动不敢动往上看；飞走了目送
    @discardableResult func butterfly(_ b: Target) -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let h = headTop(a) + P2(0, 116)
        let C = cuesOf(b, a, h)
        let E = C.end
        let r = C.r
        let P0 = C.perch != nil ? C.perch![0] : E - 0.4
        let P1 = C.perch != nil ? C.perch![1] : E - 0.3
        let sit = g.pose == "sit"
        follow(a, 0.15, P0 - 0.1, b.pos, h, only: EYES)
        follow(a, 0.15, max(0.3, r - 0.5), b.pos, h, only: [.hdy])
        key(.pup, a, [[0.4, 1], [E - 0.6, 1], [E, 0]])
        ears(a, ([[0.1, 0.5, out], [0.3, -0.3], [max(0.4, r - 0.1), -0.3], [max(0.5, r + 0.1), truthy(r) ? 0.5 : -0.3], [max(0.6, r + 0.5), -0.25]] + (C.perch != nil ? [[P0, -0.1], [P0 + 0.15, 0.6], [P0 + 0.5, 0.28], [P1, 0.28], [P1 + 0.3, -0.3]] : [[P0, -0.25]]) + [[E, 0]]))
        if r > 0.7 {
            let q = b.pos(a + r)
            let nx = d * (q[0] - g.x) - 88 * C3 * (sit ? 1 : 1.68) - 44
            let ny = 665.0 + 9.0 - q[1] - 12
            frame("n", 0)
            key(.n0, a, [[r - 0.7, 0], [r - 0.42, 1], [r + 0.5, 1], [r + 0.95, 0]]).key(.nx, a, [[0.01, 90], [r - 0.7, 90], [r - 0.32, 150], [r - 0.16, 138], [r, nx, inn], [r + 0.28, nx - 50], [r + 0.9, 90]]).key(.ny, a, [[0.01, 90], [r - 0.7, 80], [r - 0.32, 250], [r - 0.16, 236], [r, ny, inn], [r + 0.28, ny - 130], [r + 0.9, 80]]).key(.nr, a, [[r - 0.6, 0], [r - 0.3, 70], [r, 64], [r + 0.3, 40], [r + 0.8, 0]]).key(.pad, a, [[r - 0.5, 0], [r - 0.3, 1], [r + 0.3, 1], [r + 0.5, 0]])
            key(.hdy, a, [[r - 0.2, 4], [r, 26], [r + 0.3, 10]])
            if sit {
                lean(a, [[r - 0.5, 0], [r - 0.18, -10], [r, 46, inn], [r + 0.3, 14], [r + 0.9, 0]]).key(.hC, a, [[r - 0.5, g.hC], [r - 0.18, g.hC - 14], [r, g.hC + 34, inn], [r + 0.35, g.hC], [r + 0.5, g.hC]])
            }
        }
        if C.perch != nil {
            key(.ex, a, [[P0, 0], [P1, 0]]).key(.ey, a, [[P0 - 0.05, -11], [P1, -11]]).key(.hdy, a, [[P0, 0], [P0 + 0.12, -14, out], [P0 + 0.5, -6], [P1, -6], [P1 + 0.3, 10]]).key(.gx, a, [[P0, 0], [P0 + 0.6, d * 6], [P1, -d * 4]])
        }
        if C.perch != nil {
            follow(a, P1 + 0.15, E, b.pos, h)
        }
        key(.roll, a, [[P1, 0], [P1 + 0.5, C.perch != nil ? 7 : 0], [E - 0.2, C.perch != nil ? 7 : 0], [E + 0.4, 0]]).key(.tailF, a, sit ? [[0.5, 0], [1, 1], [E, 1], [E + 0.6, 0]] : [[E, 0]]).key(.tip, a, [[0.8, 0], [1.1, 1], [r, 1], [P0, 0], [P1, 0], [P1 + 0.3, 0.8], [E, 0]])
        return done("看蝴蝶，伸爪够", a, E + 0.7)
    }
    // 萤火虫：慢，静。眼睛先跟，光落到面前，低头凑上去闻，光飘走，仰头目送
    @discardableResult func firefly(_ b: Target) -> Plan {
        let a = t
        let d = dir
        let h = headTop(a) + P2(0, 116)
        let C = cuesOf(b, a, h)
        let E = C.end
        let A = C.land != nil ? C.land![0] : E
        let B = C.land != nil ? C.land![1] : E
        if C.land == nil {
            follow(a, 0.2, E, b.pos, h, amp: 0.9)
            key(.pup, a, [[0.6, 0.8], [E - 0.5, 0.9], [E + 0.2, 0]]).key(.roll, a, [[1, 5], [E - 0.5, -5], [E + 0.5, 0]])
            return done("看萤火虫", a, E + 0.8)
        }
        follow(a, 0.2, max(0.4, A - 0.1), b.pos, h, only: EYES, amp: 0.8)
        follow(a, 0.2, max(0.4, A - 0.5), b.pos, h, only: [.hdy], amp: 0.8)
        key(.ex, a, [[A, d * 11], [B, d * 9]]).key(.ey, a, [[A, 10], [B, 10]]).key(.gx, a, [[A, d * 22], [B, d * 22]]).key(.hdy, a, [[A - 0.3, -18], [A + 0.7, -44], [B, -44], [B + 0.25, -14, out]]).key(.hdx, a, [[A - 0.2, 0], [A + 0.7, 44], [B, 46], [B + 0.3, 4, out], [B + 0.8, 0]]).key(.nose, a, [[A + 0.6, 0], [A + 0.7, 0.8], [B - 0.2, 0.8], [B, 0]])
        follow(a, B + 0.3, E, b.pos, h)
        key(.pup, a, [[0.6, 0.8], [A, 1], [E - 0.5, 1], [E + 0.2, 0]]).key(.roll, a, [[1, 5], [A, 0], [A + 0.7, 8], [B, 8], [B + 0.5, -6], [E, -8], [E + 0.6, 0]])
        ears(a, [[0.4, -0.2], [B, -0.2], [B + 0.1, 0.5, out], [B + 0.4, -0.2], [E, 0]])
        return done("看萤火虫", a, E + 0.8)
    }
    // 听见动静：全身一定，头抬高，耳朵竖直，再一只一只朝那边转
    @discardableResult func listen(_ q: Ask = Ask()) -> Plan {
        let a = t
        let d = dir
        let s = or(q.side, -d)
        let up = !isLow()
        let g = goal!
        let e = earOf(s)
        let f = e == .flatA ? Ch.flatB : .flatA
        key(.hdy, a, [[0.16, 46, out], [2.9, 44], [3.5, 0]]).key(.pup, a, [[0.2, -0.35], [2.7, -0.35], [3.2, 0]])
        key(e, a, [[0.12, -0.45, out], [0.6, -0.4], [0.75, 0.75], [1.1, 0.75], [1.25, -0.4], [1.7, -0.4], [1.85, 0.85], [2.6, 0.8], [3.1, 0]]).key(f, a, [[0.12, -0.45, out], [1.3, -0.4], [1.42, 0.4], [1.6, -0.4], [2.8, -0.4], [3.2, 0]])
        key(.ex, a, [[0.3, 0], [0.38, s * 11], [1.3, s * 11], [1.4, s * 5], [1.8, s * 5], [1.88, s * 11], [2.8, s * 11], [3.1, 0]]).key(.gx, a, [[0.5, 0], [0.8, s * 24], [2.8, s * 24], [3.4, 0]]).key(.roll, a, [[1.6, 0], [1.9, 8 * s * -d], [2.7, 8 * s * -d], [3.2, 0]])
        if up {
            key(.hC, a, [[0.2, g.hC + 14, out], [2.8, g.hC + 12], [3.4, g.hC]])
        }
        key(.tail, a, [[0.2, g.pose == "stand" ? 0.8 : tr.tail.end], [2.8, g.pose == "stand" ? 0.8 : tr.tail.end], [3.4, g.tail]])
        return done("竖耳听动静", a, 3.6)
    }
    // 看窗外：仰着头坐定，只有尾巴尖一下一下地甩；看见什么了，下巴抖几下
    @discardableResult func windowWatch(_ q: Ask = Ask()) -> Plan {
        let a = t
        let d = dir
        let s = or(q.side, d)
        var yn = [[2.6, 0]]
        for i in 0..<7 {
            yn.append([2.7 + Double(i) * 0.15, 0.42]); yn.append([2.775 + Double(i) * 0.15, 0.16])
        }
        yn.append([3.8, 0])
        key(.ex, a, [[0.12, s * 11, out], [2.2, s * 8], [2.3, s * 11], [5, s * 11], [5.3, 0]]).key(.ey, a, [[0.12, -9, out], [2.2, -9], [2.3, -11], [3.6, -8], [5, -8], [5.3, 0]]).key(.gx, a, [[0.1, 0], [0.5, s * 24], [5, s * 24], [5.6, 0]]).key(.hdy, a, [[0.1, 0], [0.55, 30], [2.2, 28], [2.45, 40], [3.9, 36], [5, 28], [5.7, 0]]).key(.roll, a, [[0.2, 0], [0.6, 9], [5, 9], [5.6, 0]]).key(.hdx, a, [[0.2, 0], [0.6, 12], [2.3, 12], [2.5, 24], [3.9, 22], [5, 12], [5.6, 0]])
        key(.tailF, a, [[0.3, 0], [0.8, 1], [5, 1], [5.7, 0]]).key(.tip, a, [[0.8, 0], [1.1, 1.3], [2.2, 1.3], [2.5, 2], [3.8, 2], [4.2, 1.2], [4.9, 1.2], [5.1, 0]]).key(.yawn, a, yn).key(.pup, a, [[2.2, 0], [2.5, 0.8], [3.8, 0.8], [4.4, 0]])
        ears(a, [[0.15, -0.25, out], [2.6, -0.25], [2.8, 0.15], [3.7, 0.15], [4, -0.2], [5.2, 0]])
        bl(a, 1.6)
        bl(a, 4.5)
        return done("盯着窗外，甩尾尖", a, 5.9)
    }
    // 打盹：眼皮往下掉，头一点一点往下沉，猛地抬起来，又沉下去。首尾相接，可以循环
    @discardableResult func doze() -> Plan {
        let a = t
        var y: [[Double]] = []
        var b: [[Double]] = []
        var r: [[Double]] = []
        var f: [[Double]] = []
        let nods: [(Double, Double, Double, Double)] = [(0, 1.9, -46, 6), (2.35, 3.9, -60, -7), (4.4, 6.1, -78, 8)]
        for (s, e, dy, ro) in nods {
            for u in [0.25, 0.5, 0.75, 1] {
                y.append([lerp(s, e, u), dy * pow(u, 1.5) - (u == 0.5 ? 4 : 0)])
            }
            b.append([s + 0.25, 0.62]); b.append([lerp(s, e, 0.6), 0.74]); b.append([e - 0.1, 1])
            r.append([e, ro])
            f.append([s + 0.2, 0.1]); f.append([e, 0.5])
            y.append([e + 0.13, 10, out]); y.append([e + 0.4, 0])
            b.append([e + 0.02, 1]); b.append([e + 0.12, 0.35, out]); b.append([e + 0.4, 0.55])
            r.append([e + 0.13, -3, out]); r.append([e + 0.4, 0])
            f.append([e + 0.1, -0.2, out]); f.append([e + 0.4, 0])
        }
        b.append([6.7, 0.5])
        key(.blink, a, [[0.05, 0.5]] + b).key(.hdy, a, y).key(.roll, a, r).key(.flatA, a, f).key(.flatB, a, f)
        done("打盹，头一点一点", a, 6.8)
        tr.blink.to(t, t + 0.35, 0)
        return self
    }
    // ===== 电量 =====
    // 充电：线从画外滑过来，凑过去闻一闻，插头亮了，舒服地眯起眼
    @discardableResult func charging(_ b: Target) -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let n = max(0.4, (b.cues.near ?? a) - a)
        let h = headTop(a) + P2(0, 116)
        follow(a, 0.12, n, b.pos, h, only: EYES)
        key(.ex, a, [[n + 1.7, d * 11], [n + 2, 0]]).key(.ey, a, [[n + 1.7, 10], [n + 2, 0]]).key(.gx, a, [[n + 1.7, d * 22], [n + 2.2, 0]])
        lean(a, [[n - 0.3, 0], [n + 0.5, 58], [n + 1.5, 62], [n + 1.72, 40, out], [n + 2.6, 0]]).key(.hC, a, [[n - 0.3, g.hC], [n + 0.5, g.hC - 62], [n + 1.5, g.hC - 66], [n + 2.6, g.hC]]).key(.hdy, a, [[0.14, 10, out], [n - 0.3, -8], [n + 0.5, -58], [n + 1.5, -62], [n + 1.72, -26, out], [n + 2.5, 8], [n + 3.6, -6], [n + 4.6, 0]]).key(.hdx, a, [[n - 0.2, 0], [n + 0.5, 40], [n + 1.5, 46], [n + 1.72, 22, out], [n + 2.6, 0]]).key(.nose, a, [[n + 0.45, 0], [n + 0.55, 1], [n + 1.4, 1], [n + 1.5, 0]])
        ears(a, [[0.1, 0.5, out], [0.3, -0.2], [n + 1.5, -0.2], [n + 1.62, 0.8, out], [n + 2, 0.1], [n + 2.8, 0.4], [n + 4, 0.4], [n + 4.6, 0]])
        key(.pup, a, [[0.3, 0.5], [n + 1.5, 0.6], [n + 1.65, 1], [n + 2.2, 0]])
        key(.happy, a, [[n + 2.4, 0], [n + 2.5, 1], [n + 4, 1], [n + 4.1, 0]]).key(.blink, a, [[n + 2.2, 0], [n + 2.6, 1], [n + 4, 1], [n + 4.35, 0]]).key(.tailF, a, [[n + 1.6, 0], [n + 2, 1], [n + 4, 1], [n + 4.7, 0]]).key(.tip, a, [[n + 2, 0], [n + 2.4, 1], [n + 3.8, 1], [n + 4.1, 0]])
        return done("充电：闻一闻，眯起眼", a, n + 4.8)
    }
    // 充满：站直了一抖，尾巴竖得笔直发颤，前脚轻快踏两下
    @discardableResult func charged() -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let near = d < 0 ? "L" : "R"
        let far = d < 0 ? "R" : "L"
        let f = g.feet
        var sh = [[0.3, 0]]
        for i in 0..<6 {
            sh.append([0.38 + Double(i) * 0.085, (i % 2 != 0 ? -1 : 1) * (15 - Double(i) * 1.8)])
        }
        sh.append([1, 0])
        key(.roll, a, sh + [[1.5, -6], [2.6, 5], [3.2, 0]]).key(.hC, a, [[0.2, g.hC - 24, out], [0.6, g.hC - 10], [1.05, g.hC + 26, out], [2.8, g.hC + 20], [3.4, g.hC]]).key(.hP, a, [[0.2, g.hP - 14], [1.05, g.hP + 14, out], [2.8, g.hP + 12], [3.4, g.hP]]).key(.hdy, a, [[0.18, -22, out], [0.95, -8], [1.15, 34, out], [2.8, 26], [3.4, 0]]).key(.pup, a, [[1, 0], [1.2, 0.9, out], [2.8, 0.8], [3.3, 0]]).key(.blink, a, [[0.28, 0], [0.36, 1], [0.92, 1], [1.05, 0]])
        key(.tail, a, [[0.3, 0.8], [1, 1], [1.25, 1.95, out], [2.9, 1.9], [3.6, 1]]).key(.tip, a, [[1.2, 0], [1.4, 0.55], [2.7, 0.55], [2.9, 0]]).key(.lash, a, [[1.2, 0], [1.3, 0.07], [2.7, 0.07], [2.9, 0]])
        ears(a, [[0.3, 0.6], [0.9, 0.6], [1.1, -0.3, out], [2.8, -0.25], [3.3, 0]])
        for (n, s) in [(Foot(near + "F"), 1.3), (Foot(far + "F"), 1.56), (Foot(near + "F"), 1.82), (Foot(far + "F"), 2.08)] {
            step(n, a + s, a + s + 0.24, f[n]!, 74)
        }
        return done("充满：抖擞起来", a, 3.8)
    }
    // 低电：下巴一点点搁到爪子上，眼睛还抬着看你，眨得越来越慢，耳朵耷着
    @discardableResult func lowBattery() -> Plan {
        let a = t
        see(a + 0.2, 5.2)
        key(.hdy, a, [[0.18, -14, out], [1.4, -74], [1.9, -70], [2.6, -84], [4.6, -84], [5.8, 0]]).key(.hdx, a, [[0.3, 0], [1.4, 14], [4.6, 14], [5.8, 0]]).key(.squint, a, [[0.5, 0], [1.4, 0.62], [4.8, 0.68], [5.6, 0]]).key(.blink, a, [[2, 0], [2.4, 1], [2.75, 1], [3.2, 0.15], [3.9, 0.2], [4.2, 1], [4.6, 1], [5.2, 0]]).key(.pup, a, [[1, 0], [1.6, 0.6], [5, 0.6], [5.6, 0]]).key(.roll, a, [[1, 0], [1.6, -5], [4.6, -7], [5.6, 0]])
        key(.flatA, a, [[0.12, 0.4, out], [1.4, 1], [4.6, 1.05], [5.7, 0]]).key(.flatB, a, [[0.12, 0.3, out], [1.5, 0.85], [4.6, 0.95], [5.7, 0]]).key(.tailF, a, [[0.4, 0], [0.9, 1], [5, 1], [5.8, 0]])
        return done("低电：下巴搁到爪子上", a, 6)
    }
    // 没电：晃两下，撑不住，整个瘫到地上，最后一只耳朵也倒了。停在瘫着的姿势，直到充电
    @discardableResult func empty() -> Plan {
        let a = t
        key(.roll, a, [[0.3, -9], [0.7, 8], [1.1, -11]]).key(.hdy, a, [[0.3, -14, out], [0.55, 0], [0.85, -20], [1, -8], [1.15, -26]]).key(.blink, a, [[0.35, 0.55], [0.6, 0.3], [0.95, 0.8], [1.15, 1]]).key(.flatA, a, [[0.4, 0.5], [1.1, 0.7]])
        done("没电", a, 1.15)
        go("flat", 1.25)
        let b = t
        let q = b - 1.25
        key(.roll, q, [[0.6, -11], [1.2, 0]]).key(.hdy, q, [[0.9, 0], [1.15, -8, inn], [1.32, 5, out], [1.5, 0]]).key(.tailF, q, [[1, 1], [1.02, 1]]).key(.flatA, q, [[1, 0.7], [1.3, 1.1, out], [1.9, 1.05]]).key(.flatB, q, [[1.6, 0], [2.3, 1.05, inn]])
        st("没电：瘫倒了", b, b + 1.6)
        t = b + 1.6
        return self
    }
}
