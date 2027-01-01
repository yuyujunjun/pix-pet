// 计划：把动作编成轨道和落脚表。只有数据和查询，动作写在别的文件里
import Foundation
/// 骨架尺寸：唯一一套，不随动作改变
enum RIG { static let half = 148.0, rC = 146.0, rM = 163.0, rP = 158.0, rN = 130.0, up = 15.0, side = 56.0, upper = 128.0, fore = 128.0, femur = 124.0, tibia = 124.0, hock = 74.0, headR = 195.0 }
enum REST { static let hC = 212.0, hP = 206.0, headU = 65.0 }
/// 能站的面：左右两头、高度、纵深
public struct Deck: Equatable { public var id: String, x0: Double, x1: Double, y: Double, z: Double, d: Double // d 是前后各有多深
    public init(id: String, x0: Double, x1: Double, y: Double, z: Double, d: Double = 1e9) { (self.id, self.x0, self.x1, self.y, self.z, self.d) = (id, x0, x1, y, z, d) } }
let FLOOR = Deck(id: "floor", x0: -1e6, x1: 1e6, y: 0, z: 26)
/// 钻得进去的东西
public struct Nook { public var id: String, x: Double, half = 455.0, back = 425.0, zb = -190.0, zf = 300.0, H = 165.0 }
let ROOMY: [String: [Double]] = ["stand": [175, 190], "sit": [255, 165], "low": [345, 215], "bed": [295, 200], "sploot": [430, 200], "splootNap": [430, 200], "lounge": [430, 200], "loungeNap": [430, 200]] // 前一个是身后要留多少，后一个是身前；趴在台边的几种都用 bed
/// 一步
final class Step { var a: Double, b: Double, p: P2, q: P2, lift: Double, leap: [Double]?, y0: Double?, y1: Double?, swing: Swing?, slide: Bool, kick: [Double]?, from: (t: Double, q: P2)?, brisk: Bool, air: Bool, dangle: P3? // dangle：没有落点，一直悬在肩胯旁边（往前、往外、往上），等下一步才落地
    init(a: Double, b: Double, p: P2, q: P2, lift: Double = 0, leap: [Double]? = nil, y0: Double? = nil, y1: Double? = nil, swing: Swing? = nil, slide: Bool = false, kick: [Double]? = nil, brisk: Bool = false, air: Bool = false, dangle: P3? = nil) { self.dangle = dangle; self.a = a; self.b = b; self.p = p; self.q = q; self.lift = lift; self.leap = leap; self.y0 = y0; self.y1 = y1; self.swing = swing; self.slide = slide; self.kick = kick; self.brisk = brisk; self.air = air }
    var copy: Step { let s = Step(a: a, b: b, p: p, q: q, lift: lift, leap: leap, y0: y0, y1: y1, swing: swing, slide: slide, kick: kick, brisk: brisk, air: air, dangle: dangle); s.from = from; return s } }
/// 跑动中腾空的那一下
struct Swing { var h0 = 0.0, H = 0.0, e = 1.0, m0 = P2(0, 0), m1 = P2(0, 0), B: P2? = nil }
/// 某一刻一只脚在哪
public struct FootAt { public var x: Double, z: Double, h: Double, lock = false, p = 0.0, run = false, slide = false, free = 0.0, rot = 0.0, pull = 0.0, on = 0.0, fold = 0.0, over = 0.0, toe = 0.0, fr: (P3, P3)? = nil } // toe 踮起来几成， over 越过前沿几成，fr 那时爪子朝哪、爪背朝哪（见 Prop）
struct Lock { var a: Double, b: Double, why: String, slack = 0.0 }
struct Jump { var a: Double, b: Double, h: Double, dy = 0.0 }
struct Twitch { var t: Double, j: Int, k: Double, from: Double }
public struct Ref { var t: Double, x: Double, z: Double, m: Double }
struct State { var name: String, a: Double, b: Double, till: Double, soft = false }
enum LookKind: Int { case look, glance, ear, snooze, stir, drowsy }
final class Look { var kind: LookKind, a: Double, e: Double, slow = 0.0, nb = false, j = 1, snap = 1.0; init(_ k: LookKind, a: Double, e: Double, nb: Bool = false, j: Int = 1, snap: Double = 1) { kind = k; self.a = a; self.e = e; self.nb = nb; self.j = j; self.snap = snap } }
final class Call { var ask: Double, a: Double, e: Double, kind: LookKind, parts: [Look], merged = 0; init(ask: Double, a: Double, e: Double, kind: LookKind, parts: [Look]) { self.ask = ask; self.a = a; self.e = e; self.kind = kind; self.parts = parts } }
struct Voice { var id: String? = nil; var kind: String? = nil; var a: Double, b: Double, k: Double }
struct Bite { var id: String? = nil; var part = "mouth"; var t: Double; var out = 0.0; var ok: Bool? = nil } // out 舌头伸出多少；ok 碰到没有，只判一次
struct Nav { var t0: Double, t1: Double, th: [Double], ka: [Double], v: [Double], ph: [Double] }
/// 姿势目标
final class Goal { var ch: [Ch: Double], pose: String, feet: [Foot: P2] = [:], m: Double, z: Double, pel = 0.0, x = 0.0, fromLow = false
    init(_ s: Stance, pose: String, m: Double, z: Double) { ch = s.ch; self.pose = pose; self.m = m; self.z = z }
    subscript(_ c: Ch) -> Double { ch[c] ?? 0 }
    var hC: Double { self[.hC] }; var hP: Double { self[.hP] }; var headF: Double { self[.headF] }; var headU: Double { self[.headU] }; var cmp: Double { self[.cmp] }; var w: Double { self[.w] }; var h: Double { self[.h] }; var sit: Double { self[.sit] }; var tail: Double { self[.tail] }; var tuck: Double { self[.tuck] }; var blink: Double { self[.blink] }; var ring: Double { self[.ring] } }
struct Mod { var k = 1.0, v = 1.0 }

public final class Plan {
    var deck = FLOOR, nook: Nook?, places: [(t: Double, deck: Deck, nook: Nook?)] = [(-1e9, FLOOR, nil)], planes = [FLOOR], room: [Double] = [-1e6, 1e6], wall: [Double] = [-1e6, 1e6]
    let tr: Tracks
    var pace = 1.0, looks: [Look] = [], voice: [Voice] = [], bites: [Bite] = [], heard: [Double] = [], nav: Nav?, phase = 0.0, seed: Int32
    var refs: [Ref], jumps: [Jump] = [], earTw: [Twitch] = [], states: [State] = [], calls: [Call] = [], steps: PerFoot<[Step]>
    var t = 0.0, dir: Double, awake = false, locks: [Lock] = [], moveTill: Double?, goal: Goal!, since: Double?, noticed = -1e9
    var down = false, falling = false, asleep = false, mod: Mod?, base: [Ch: Double] = [:], live: String?, lastEv: String?, lastPace: String?, flip: Double?, lead = 0.0, hopT: Double?, toeline: Double?
    var rims: [(x: [Double], h: Double)] = [], run: Lap?, laps: [Lap]?, hot: Hot?, extra = Extra()
    init(x: Double = 1350, right fr: Bool = false, seed: Int32 = 7) {
        self.seed = seed; dir = fr ? 1 : -1; let y = fr ? 0.3 : PI - 0.3
        tr = Tracks([.x: x, .z: 26, .yawC: y, .yawP: y, .yawH: fr ? 0 : PI, .hC: REST.hC, .hP: REST.hP, .headF: 62, .headU: REST.headU, .blink: 1, .w: 1])
        refs = [Ref(t: -1e9, x: x, z: 26, m: fr ? -1 : 1)]; steps = PerFoot { _ in [] }
        for f in FEET { let q = refFoot(f, x, fr ? -1 : 1); steps[f] = [Step(a: -1e9, b: -1e9, p: q, q: q)] } }

    func rnd() -> Double { seed = seed &+ 0x6D2B79F5; let s = UInt32(bitPattern: seed); var t = (s ^ s >> 15) &* (1 | s); t = (t &+ (t ^ t >> 7) &* (61 | t)) ^ t; return Double(t ^ t >> 14) / 4294967296 }
    func placeAt(_ t: Double) -> (t: Double, deck: Deck, nook: Nook?) { places.last { $0.t <= t } ?? places[0] }
    func place(_ t: Double, _ deck: Deck, _ nook: Nook?) { self.deck = deck; self.nook = nook; places.append((t, deck, nook)) }
    /// 把身体中心挪到这个面放得下的地方；d 朝向
    func fit(_ x: Double, _ d: Double, _ how: String) -> Double { let r = ROOMY[how]!, lo = deck.x0 + (d > 0 ? r[0] : r[1]), hi = deck.x1 - (d > 0 ? r[1] : r[0]); return lo > hi ? (lo + hi) / 2 : clamp(x, lo, hi) }
    func berth(_ pose: String) -> String { ROOMY[pose] == nil ? "bed" : pose }
    func inside(_ x: Double, _ s: Deck? = nil) -> Double { let s = s ?? deck; return clamp(x, s.x0 + 36, s.x1 - 36) }
    /// 脚只落在台面上：左右、前后都不出边
    func inside(_ q: P2) -> P2 { P2(inside(q[0]), clamp(q[1], deck.z - deck.d, deck.z + deck.d)) }
    /// 趴着时四只脚的位置；m=1 朝左
    func refFoot(_ f: Foot, _ x: Double, _ m: Double, _ z: Double = 26) -> P2 {
        let near = f.left == (m > 0), u: Double, y: Double
        if f.front { (u, y) = near ? (288, 697) : (112, 682) } else { (u, y) = near ? (528, 659) : (585, 632) }
        return P2(inside(x + m * (u - REFX)), (y - G) / K + z - 26) }
    func st(_ name: String, _ a: Double, _ b: Double, _ till: Double? = nil, _ soft: Bool = false) { states.append(State(name: name, a: a, b: b, till: till ?? b, soft: soft)) }
    func lock(_ a: Double, _ b: Double, _ why: String, _ slack: Double = 0) { locks.append(Lock(a: a, b: b, why: why, slack: slack)) }
    func lockAt(_ t: Double) -> Lock? { locks.first { t >= $0.a - 1e-9 && t < $0.b - 1e-9 } }
    @inline(__always) func at(_ n: Ch, _ t: Double) -> Double { tr[n].at(t) }
    func dir2(_ t: Double) -> Double { cos(at(.yawC, t)) > 0 ? 1 : -1 }
    func stateAt(_ t: Double) -> State { states.last { $0.a <= t } ?? states[0] }
    func footing(_ s: Step) -> Double { s.y1 ?? placeAt(s.a).deck.y }
    func lastStep(_ f: Foot) -> Step { steps[f][steps[f].count - 1] }

    private func over(_ s: Step) -> Double { var h = 0.0; for r in rims { for x in r.x where (s.p[0] - x) * (s.q[0] - x) < 0 { h = max(h, r.h + 26) } }; return h }
    func foot(_ f: Foot, _ t: Double) -> FootAt {
        let L = steps[f]; let s = L.last { $0.a <= t } ?? L[0]
        let fl = at(.fl, t), y1 = footing(s), y0 = s.y0 ?? y1
        if let D = s.dangle { let c = anchor(f, t), y = at(f.front ? .yawC : .yawP, t), k = f == .LF || f == .RF ? 0 : at(.kick, t) * (f.left == (cos(y) < 0) ? 1 : 0.25), w = c + up3(fwd(y) * (D[0] + 105 * k) + left(y) * (f.left ? D[1] : -D[1])) + P3(0, 0, D[2] + 60 * abs(k)), u = ease((t - s.a) / 0.36), r = P3(s.p[0], s.p[1], s.y0! - at(.fl, s.a)); let q = r + (w - r) * u; return FootAt(x: q[0], z: q[1], h: q[2], p: 0.5) }
        if t >= s.b { return FootAt(x: s.q[0], z: s.q[1], h: y1 - fl, lock: true, p: 1) }
        if s.swing != nil { return swingAt(s, t) }
        let p = (t - s.a) / (s.b - s.a)
        if s.slide { let e = 1 - (1 - p) * (1 - p), q = L2(s.p, s.q, e); return FootAt(x: q[0], z: q[1], h: 0, run: true, slide: true) }
        if let leap = s.leap { // 腾空：相对躯干收腿
            let c = anchor(f, t), c0 = anchor(f, s.a), c1 = anchor(f, s.b), d = dir2(t)
            let r0 = P3(s.p[0] - c0[0], s.p[1] - c0[1], y0 - at(.fl, s.a) - c0[2]), r1 = P3(s.q[0] - c1[0], s.q[1] - c1[1], y1 - at(.fl, s.b) - c1[2])
            let kick = s.kick.map { sin(2 * PI * ($0[0] * p + $0[1])) } ?? 0, V = leap.count > 2 ? leap : leap + leap, g = ease((p - 0.06) / 0.3)
            let tuck = P3(d * (lerp(V[0], V[2], g) - 34 * kick), (r0[1] + r1[1]) / 2, lerp(V[1], V[3], g) + 62 * kick), e = ease(p), k = (1 - pow(1 - bump(p), 1.6)) * 0.85
            let m = r0 + (r1 - r0) * e, r = m + (tuck - m) * k
            return FootAt(x: c[0] + r[0], z: c[1] + r[1], h: max(min(y0, y1) - fl, c[2] + r[2]), p: p) }
        let e = s.brisk ? p * p * (3 - 2 * p) : ease(p), q = s.from.map { L2($0.q, s.q, ease((t - $0.t) / (s.b - $0.t))) } ?? s.q, w = L2(s.p, q, e), sp = sin(PI * p)
        return FootAt(x: w[0], z: w[1], h: sp < 0 ? .nan /* 还没到抬脚的时候，没有答案 */ : lerp(y0, y1, p) - fl + max(s.lift * pow(sp, 1.25), rims.isEmpty ? 0 : over(s) * pow(sp, 0.8)), p: p) }
    /// 站在哪个面，前后位置就归哪个面：台面只有一道，地上才有宽窄可挑。走（travel）、跑（dash）、摆姿势（aim）都过这里，谁叫他去多深都一样
    func depth(_ z: Double) -> Double { lip(deck) == nil ? z : deck.z }
    func anchor(_ f: Foot, _ t: Double) -> P3 { let F = f.front, a = at(F ? .yawC : .yawP, t), s = (F ? 1 : -1) * RIG.half; return P3(at(.x, t) + cos(a) * s, at(.z, t) + sin(a) * s, at(F ? .hC : .hP, t) + airAt(t, F)) }
    public func airAt(_ t: Double, _ front: Bool) -> Double { var h = 0.0; for j in jumps { let u = clamp((t - j.a - (front ? -0.05 : 0.07)) / (j.b - j.a)); h += j.h * 4 * u * (1 - u) + (j.dy != 0 ? j.dy * (u - clamp((t - j.a) / (j.b - j.a))) : 0) }; return h }
    func home(_ f: Foot, _ t: Double) -> P2 { let a = at(f.front ? .yawC : .yawP, t); return P2(at(.x, t), at(.z, t)) + fwd(a) * (f.front ? RIG.half + 14 : -RIG.half + 8) + left(a) * (f.left ? RIG.side : -RIG.side) }
    func step(_ f: Foot, _ a0: Double, _ b0: Double, _ q: P2, _ lift: Double = 34, _ leap: [Double]? = nil) { let last = lastStep(f); var a = a0, b = b0; if a < last.b { b += last.b - a; a = last.b }; steps[f].append(Step(a: a, b: b, p: last.q, q: inside(q), lift: lift, leap: leap, y0: footing(last), y1: deck.y)) }
    /// 迈一只脚，同时离地的不超过两只
    @discardableResult func stepSafe(_ f: Foot, _ a0: Double, _ d: Double, _ q: P2, _ lift: Double) -> Double { let o = FEET.filter { $0 != f }.map { lastStep($0).b }.sorted(by: >), a = max(a0, o[1], lastStep(f).b); step(f, a, a + d, q, lift); return a + d }
    @discardableResult func twitch(_ t: Double, _ j: Double = 2, _ k: Double = 1, _ from: Double? = nil) -> Plan { earTw.append(Twitch(t: t, j: Int(j), k: k, from: from ?? since ?? -1e9)); return self }
    @discardableResult func blinkAt(_ t: Double) -> Plan { tr.blink.to(t, t + 0.09, 1).to(t + 0.11, t + 0.24, 0); return self }
    func refAt(_ t: Double, _ v: V) -> Ref { var r = refs.last { $0.t <= t } ?? refs[0]; if v.flop != 0 { r.z -= 62 * clamp(v.flop) }; return r }
}
