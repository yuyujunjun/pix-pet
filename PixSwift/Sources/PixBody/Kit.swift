// 数和轨道。世界坐标：X 向右，Z 朝观众，H 离地；朝向角 PI 朝左，PI/2 正对观众，0 朝右
import Foundation
public typealias P2 = SIMD2<Double>
public typealias P3 = SIMD3<Double>
let PI = Double.pi, G = 665.0, K = 0.35, REFX = 480.0, RAD = Double.pi / 180
@inline(__always) func clamp(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(b, max(a, x)) }
@inline(__always) func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
@inline(__always) func ease(_ x: Double) -> Double { let u = clamp(x); return u * u * u * (u * (6 * u - 15) + 10) }
@inline(__always) func sign(_ x: Double) -> Double { x > 0 ? 1 : x < 0 ? -1 : 0 }
@inline(__always) func bump(_ u: Double) -> Double { if u <= 0 || u >= 1 { return 0 }; let s = sin(PI * u); return s * s }
@inline(__always) func hypot(_ a: Double, _ b: Double, _ c: Double) -> Double { (a * a + b * b + c * c).squareRoot() }
@inline(__always) func len(_ v: P3) -> Double { (v * v).sum().squareRoot() }
@inline(__always) func L2(_ p: P2, _ q: P2, _ t: Double) -> P2 { p + (q - p) * t }
@inline(__always) func fwd(_ a: Double) -> P2 { P2(cos(a), sin(a)) }
@inline(__always) func left(_ a: Double) -> P2 { P2(sin(a), -cos(a)) }
func jsRound(_ x: Double) -> Double { (x + 0.5).rounded(.down) }

/// 缓动：out 快起慢收，inn 越来越快
enum Ease: Int { case ease, out, inn, stop, lin, leap
    func callAsFunction(_ x: Double) -> Double { let u = clamp(x)
        switch self { case .ease: return PixBody.ease(u); case .out: return 1 - (1 - u) * (1 - u) * (1 - u); case .inn: return u * u; case .stop: return 1 - (1 - u) * (1 - u); case .lin: return u; case .leap: return lerp(u * u * (3 - 2 * u), u, 0.55) } } }
/// 关键帧写成 [秒, 值] 或 [秒, 值, 缓动]，第三个数用这几个记号
let out = 9001.0, inn = 9002.0, lin = 9004.0
extension Array where Element == Double { var easing: Ease { count > 2 ? Ease(rawValue: Int(self[2]) - 9000) ?? .ease : .ease } }

/// 一条通道随时间的值：过渡可以叠加；cut 保留当时的值和速度，中途改主意也不跳
public final class Track {
    struct Seg { var a: Double, b: Double, dv: Double, f = Ease.ease, ys: [Double]? = nil, dt = 0.0, y0 = 0.0, back = false }
    struct Ep { var t: Double, v: Double, vel = 0.0, d = 1.0, s: [Seg] = [] }
    var ep: [Ep]
    init(_ v: Double) { ep = [Ep(t: -1e9, v: v)] }
    func at(_ t: Double) -> Double { ep.withUnsafeBufferPointer { E in
        var n = 0; for i in 0..<E.count where E[i].t <= t { n = i }
        let w = 1 - clamp((t - E[n].t) / E[n].d); var r = E[n].v + E[n].vel * E[n].d / 2 * (1 - w * w)
        E[n].s.withUnsafeBufferPointer { S in for i in 0..<S.count where t > S[i].a { r += t >= S[i].b ? S[i].dv : S[i].ys != nil ? Track.curve(S[i], t) : S[i].dv * S[i].f((t - S[i].a) / (S[i].b - S[i].a)) } }
        return r } }
    private static func curve(_ s: Seg, _ t: Double) -> Double { let ys = s.ys!, n = ys.count - 1, q = clamp((t - s.a) / s.dt, 0, Double(n)), i = min(n - 1, Int(q)); return lerp(ys[i], ys[i + 1], q - Double(i)) - s.y0 }
    var end: Double { let e = ep[ep.count - 1]; var q = 0.0; for s in e.s { q += s.dv }; return e.v + e.vel * e.d / 2 + q }
    @discardableResult func to(_ a: Double, _ b: Double, _ v: Double, _ f: Ease = .ease) -> Track { let d = v - end; ep[ep.count - 1].s.append(Seg(a: a, b: b, dv: d, f: f)); return self }
    @discardableResult func to(_ a: Double, _ b: Double, _ v: Double, _ f: Double) -> Track { to(a, b, v, Ease(rawValue: Int(f) - 9000) ?? .ease) }
    /// 从 a 起由动作接管：还没开始的“回到平常”作废，直接走向第一个真目标
    func yielding(_ a: Double, _ list: [[Double]]) -> [[Double]] {
        let v = end, n = ep.count - 1; guard let i = list.firstIndex(where: { abs($0[1] - v) > 1e-6 }) else { return list }
        if (i > 0 && list[i - 1][0] > 0.3) || ep[n].s.isEmpty || !ep[n].s.allSatisfy({ $0.back && $0.a >= a - 1e-6 }) { return list }
        ep[n].s = []; return Array(list[i...]) }
    func curve(_ a: Double, _ b: Double, _ ys: [Double], _ dt: Double) { let y0 = end; ep[ep.count - 1].s.append(Seg(a: a, b: b, dv: ys[ys.count - 1] - y0, ys: ys, dt: dt, y0: y0)) }
    func drop(_ t: Double) { if ep[ep.count - 1].t > t { ep = ep.filter { $0.t <= t } } }
    func hold(_ t: Double) { drop(t); ep.append(Ep(t: t, v: at(t))) }
    func rate(_ t: Double, _ h: Double = 1.0 / 60) -> Double { (at(t) - at(t - h)) / h }
    func fold(_ t: Double) {
        while ep.count > 1 && ep[1].t <= t { ep.removeFirst() }
        if ep[0].t > t || t < ep[0].t + ep[0].d { return }
        var e = ep[0]; e.v += e.vel * e.d / 2; e.vel = 0; e.t = -1e9; var keep: [Seg] = []; for s in e.s { if s.b > t { keep.append(s) } else { e.v += s.dv } }; e.s = keep; ep[0] = e }
    /// 转到一半被换掉：顺势再转一点就收，不冲过原来要转到的地方
    func coast(_ t: Double, _ d: Double) { let v = at(t), e = end; cut(t, d, min(v - 0.12, e - 0.12), max(v + 0.12, e + 0.12)) }
    func unwind(_ n: Double) { if n != 0 { for i in ep.indices { ep[i].v -= 2 * PI * n } } }
    func cut(_ t: Double, _ d0: Double = 0.45, _ lo: Double = -1e9, _ hi: Double = 1e9) {
        drop(t); let h = 1e-3, v = at(t), vel = (v - at(t - h)) / h; var d = d0; let e = v + vel * d / 2, l = e > hi ? hi : e < lo ? lo : e
        if l != e { d = abs(vel) > 1e-6 ? min(d, max(0.03, 2 * (l - v) / vel)) : d }
        ep.append(Ep(t: t, v: v, vel: vel, d: d)) }
}

public enum Foot: Int, CaseIterable { case LF, RF, LH, RH
    var front: Bool { rawValue < 2 }; var left: Bool { rawValue & 1 == 0 }; var mate: Foot { Foot(rawValue: rawValue ^ 1)! }
    init(_ s: String) { self = s == "LF" ? .LF : s == "RF" ? .RF : s == "LH" ? .LH : .RH } }
let FEET = Foot.allCases
/// 四只脚各一份
struct PerFoot<T> { var a: [T]; init(_ f: (Foot) -> T) { a = FEET.map(f) }
    subscript(_ f: Foot) -> T { get { a[f.rawValue] } set { a[f.rawValue] = newValue } }
    subscript(_ s: String) -> T { get { self[Foot(s)] } set { self[Foot(s)] = newValue } } }
/// 抬起来做事的爪子：n 近前爪，f 远前爪，k 近后腿
public enum Paw: String, CaseIterable { case n, f, k
    var i: Int { self == .n ? 0 : self == .f ? 1 : 2 } }
let PAWCH: [[Ch]] = Paw.allCases.map { p in ["0", "x", "y", "r", "k"].map { Ch(p.rawValue + $0) } } // 权重、前后、高度、转角、参考系
