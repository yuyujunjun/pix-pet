// 姿势状态机。姿势转换只看这里的表：从哪、到哪、放哪一段。执行代码不认动作名。
// 状态：stand 站 / sit 坐 / lie 趴 / loaf 揣手 / sleep 睡 / flat 瘫 / belly 仰躺 / air 腾空；half、falling 是趴下起身的半路（falling：正在趴下而且过半）；walk、run 是在走、在跑
import Foundation
enum Clip { case none, getUp, slow, halt, relie, rise, dropOff, openEyes, lieDown(Bool) }
struct Edge { var from: String, to: String, clip: Clip, sec: Double }
/// 一行一条边，先写的优先：同一个动作能接受几种姿势时，取最先对上的那条，所以半路上总是去更近的一头。秒数是照真实动作量的
let EDGES: [Edge] = { let L: [(String, String, Clip, Double)] = [
    ("sit", "stand", .getUp, 1.15), ("walk", "stand", .slow, 0.02), ("run", "stand", .halt, 0.42), ("stand", "stand", .none, 1), ("lie", "lie", .relie, 1), ("sleep", "sleep", .relie, 1),
    ("falling", "lie", .lieDown(false), 0.95), ("falling", "sleep", .lieDown(true), 2.15), ("falling", "stand", .rise, 1.35), ("half", "stand", .rise, 0.88), ("half", "lie", .lieDown(false), 1.13), ("half", "sleep", .lieDown(true), 2.33),
    ("stand", "lie", .lieDown(false), 2.2), ("stand", "sleep", .lieDown(true), 3.4), ("lie", "stand", .rise, 1.5), ("sleep", "stand", .rise, 1.5), ("lie", "sleep", .dropOff, 1.2), ("sleep", "lie", .openEyes, 1)]
    return L.map { Edge(from: $0.0, to: $0.1, clip: $0.2, sec: $0.3) } }()
func edgeOf(_ from: String, _ needs: [String]? = nil) -> Edge? { EDGES.first { $0.from == from && (needs == nil || needs!.contains($0.to)) } }
/// 启动时算好：从每种状态到每种姿势最快怎么走。ROUTES[从][到]：sec 秒数，first 第一条边，via 途经
struct Way { var sec: Double, first: Edge?, via: [String] }
let ROUTES: [String: [String: Way]] = { var all: [String: [String: Way]] = [:]
    for s in Set(EDGES.map { $0.from }) { var R = [s: Way(sec: 0, first: edgeOf(s, [s]), via: [])], open = [s]
        while !open.isEmpty { open = open.enumerated().sorted { (R[$0.element]!.sec, $0.offset) < (R[$1.element]!.sec, $1.offset) }.map { $0.element }; let u = open.removeFirst()
            for e in EDGES where e.from == u && e.to != u { let sec = R[u]!.sec + e.sec; if let q = R[e.to], q.sec <= sec { continue }; R[e.to] = Way(sec: sec, first: u != s ? R[u]!.first ?? e : e, via: u == s ? [] : R[u]!.via + [u]); open.append(e.to) } }
        all[s] = R }
    return all }()
func nearest(_ from: String, _ needs: [String]) -> String? { var r: String?, m = Double.infinity; for n in needs { if let q = ROUTES[from]?[n], q.sec < m { m = q.sec; r = n } }; return r }

extension Plan {
    /// 切断以后算什么姿势
    func poseNow() -> String { let w = at(.w, t); return !down ? "stand" : w < 0.98 ? (falling && w > 0.5 ? "falling" : "half") : asleep ? "sleep" : "lie" }
    private func play(_ c: Clip, _ T: Double, _ go: Bool) { switch c { case .none: break; case .getUp: getUp(T); case .slow: slow(T); case .halt: halt(T); case .relie: relie(); case .rise: rise(go); case .dropOff: dropOff(); case .openEyes: openEyes(); case .lieDown(let z): lieDown(z) } }
    /// 在走、在跑就停下来
    @discardableResult func stop(_ T: Double, _ now: Bool = false) -> Plan { if now && running(T) == nil && abs(abs(cos(at(.yawC, T))) - cos(0.3)) < 0.06 { return halt(T) }; play(edgeOf(running(T) != nil ? "run" : "walk", ["stand"])!.clip, T, false); return self }
    @discardableResult func slow(_ T: Double) -> Plan { let v = navAt(T).v; var g = Ask(), o = Ask(); g.brake = max(60, v * v / 400); o.events = 0; o.pace = "行走"; return travel([g], o) }
    /// 换到这个动作要的姿势。moving：正在走；go：接着就要走。返回到了什么姿势，和本来就是这样时的回执
    func enter(_ T: Double, _ row: Action, moving: Bool, go: Bool) -> (pose: String, note: String?) {
        if moving { if go || row.flow { return ("stand", nil) }; stop(T) }
        let from = moving ? "stand" : poseNow(), e = row.need != nil ? ROUTES[from]![nearest(from, row.need!)!]!.first! : edgeOf(from)!, same = e.from == e.to && row.same != nil
        if same, let still = row.still { still(self) } else { play(e.clip, T, go) }; if e.to == "stand" && !go { settled() }; return (e.to, same ? row.same : nil) }
    /// 坐着、坐到一半：站起来
    @discardableResult func getUp(_ T: Double) -> Plan { cutAt(T, true); dir = cos(tr.yawC.end) > 0 ? 1 : -1; anew(T); turnInto("stand", T); steady(T); down = false; awake = true; return self }
    /// 趴着闭上眼睡
    @discardableResult func dropOff() -> Plan { relie(); let T = t; if at(.blink, T) < 1 || at(.h, T) > 0 { tr.blink.to(T, T + 0.7, 1); tr.h.to(T, T + 1.2, 0); st("入睡", T, T + 1.2); t = T + 1.2 }; return self }
    /// 睡醒但不起身：睁开眼趴着
    @discardableResult func openEyes() -> Plan { relie(); let a = t; twitch(a + 0.15, 0, 1, a); tr.blink.to(a + 0.2, a + 0.9, 0.3); tr.h.to(a + 0.1, a + 1, 0.5); st("休息", a, a + 1); t = a + 1; return self }
    /// 已经趴着醒着：把头和眼皮放回平常
    @discardableResult func relax() -> Plan { relie(); tr.blink.to(t, t + 0.3, 0.3); tr.h.to(t, t + 0.4, 0.5); return self }
}
