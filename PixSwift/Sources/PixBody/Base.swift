// 最基本的几样：站、趴、起身、小步换脚、转头。别的动作都搭在它们上面
import Foundation
private func pick(_ d: Double, _ a: [Foot], _ b: [Foot]) -> [Foot] { d < 0 ? a : b }
extension Plan {
    /// 小步走 t0–t1，一轮 T 秒。返回最后一只脚落地的时刻
    @discardableResult func gait(_ t0: Double, _ t1: Double, _ T: Double, _ lift: Double = 36, _ seq: [Foot]? = nil) -> Double {
        let order = seq ?? pick(dir, [.LH, .LF, .RH, .RF], [.RH, .RF, .LH, .LF]), sw = 0.33 * T; var e = t1, j = 0
        while t0 + Double(j) * T / 4 < t1 + T { let f = order[j % 4], a = t0 + Double(j) * T / 4, land = a + sw, cur = lastStep(f).q, q = home(f, min(t1, land + 0.335 * T)), d = Foundation.hypot(q[0] - cur[0], q[1] - cur[1]); j += 1; if d < 9 { continue }
            let b = a + max(sw, min(d / 1800, T / 2)); step(f, a, b, q, lift * clamp(0.55 + d / 260, 0.6, 1.05)); e = max(e, b) } // 步子急、又要跨得远时，爪子在空中多留一会儿
        return e }
    @discardableResult func sleep(_ d: Double) -> Plan { st("睡觉", t, t + d); t += d; return self }
    @discardableResult func wake() -> Plan {
        let a = t, k = tr; twitch(a + 0.15, 0); twitch(a + 0.5, 1, 0.7); k.blink.to(a + 0.55, a + 0.95, 0.5).to(a + 1.05, a + 1.35, 0.95).to(a + 1.6, a + 1.95, 0); k.h.to(a + 0.7, a + 1.9, 0.5); k.tilt.to(a + 0.9, a + 1.7, 0.35).to(a + 2, a + 2.6, 0); st("睁眼", a, a + 2.1, a + 3.7); t = a + 2.1
        let b = t // 起身：前爪撑住 → 重心前移 → 后腿撑臀
        k.h.to(b, b + 0.28, 0.34).to(b + 0.26, b + 0.95, 0.95); k.w.to(b + 0.2, b + 1.42, 0); k.hC.to(b + 0.22, b + 0.9, 262).to(b + 0.95, b + 1.4, 256); k.hP.to(b + 0.62, b + 1.42, 270).to(b + 1.42, b + 1.8, 262); k.x.to(b + 0.22, b + 1.45, k.x.end + dir * 72)
        k.headF.to(b + 0.2, b + 1.2, 78); k.headU.to(b + 0.2, b + 1.1, 112); k.tail.to(b + 0.55, b + 1.6, 1); if nook != nil { k.tailIn.to(b, b + 0.6, 1) }; st("起身", b, b + 1.6); t = b + 1.6; awake = true; return self }
    /// 从当前姿势站起来：趴得越浅用时越短。睡着时先动耳朵、睁眼、抬头，身体随后
    @discardableResult func rise(_ go: Bool = false) -> Plan {
        let a = t, k = tr, w0 = at(.w, a), S = lerp(0.5, 1, w0), zz = at(.blink, a) > 0.6 && w0 > 0.5, b = a + (zz ? 0.28 : 0.04), X = standAt()
        if zz { twitch(a + 0.12, 0, 0.9, a); twitch(a + 0.3, 1, 0.6, a); k.blink.to(a + 0.04, a + 0.26, 0.45).to(a + 0.36, a + 0.7, 0); k.h.to(a, a + 0.42, 0.5) } else { k.blink.to(a, a + 0.25, 0) }
        k.tilt.to(a, a + 0.4, 0); k.look.to(a, a + 0.4, 0); k.h.to(b, b + (zz ? 0.8 : 0.56) * S, 0.95); k.w.to(b + 0.1 * w0, b + 1.3 * S, 0); k.x.to(b + 0.12 * S, b + 1.4 * S, X[0]); k.z.to(b + 0.12 * S, b + 1.4 * S, X[1]) // 醒着时先抬头，马上看得出要起来
        k.hC.to(b + 0.1 * S, b + 0.85 * S, 262).to(b + 0.95 * S, b + 1.4 * S, 256); k.hP.to(b + 0.4 * S, b + 1.36 * S, 270).to(b + 1.36 * S, b + 1.36 * S + 0.4, 262) // 前身先撑起，后腿再顶
        k.headF.to(b, b + S, 78); k.headU.to(b, b + S, 112); k.tail.to(b + 0.4 * S, b + 1.5 * S, 1); if nook != nil { k.tailIn.to(b, b + 0.5, 1) }; t = b + (go ? 1.32 : 1.5) * S; st("起身", a, t); awake = true; down = false; return self }
    /// 四只脚现在的（或正要落下的）位置，最适合身体站在哪里
    func standAt() -> P2 { var s = P2(0, 0); for f in FEET { let a = tr[f.front ? .yawC : .yawP].end, r = f.front ? RIG.half + 14 : -RIG.half + 8, l = f.left ? RIG.side : -RIG.side; s += (lastStep(f).q - fwd(a) * r - left(a) * l) / 4 }; return s }
    /// 原地站好：离自然站位太远的脚收回来
    @discardableResult func settle() -> Double { var c = t, e = t; for f in [Foot.LF, .RH, .RF, .LH] { let l = lastStep(f), h = home(f, 1e9); if Foundation.hypot(h[0] - l.q[0], h[1] - l.q[1]) > 62 { e = stepSafe(f, max(c, l.b), 0.3, h, 26); c = e - 0.06 } }; return e }
    @discardableResult func settled() -> Plan { st("站着", t, t); settle(); return self }
    /// 本来就趴着，把被打断的零件放回趴姿
    @discardableResult func relie() -> Plan { let a = t, r = refs[refs.count - 1]; for (n, v) in [(Ch.w, 1.0), (.hC, REST.hC), (.hP, REST.hP), (.headF, 62), (.headU, REST.headU), (.tail, 0), (.tailIn, 0), (.x, r.x), (.z, r.z), (.tilt, 0), (.look, 0)] where abs(tr[n].end - v) > 1e-6 { tr[n].to(a, a + 0.5, v) }; return self }
    @discardableResult func stretch() -> Plan {
        let a = t, k = tr, d = dir, x = k.x.end, C = x + d * RIG.half, f = pick(d, [.LF, .RF, .LH, .RH], [.RF, .LF, .RH, .LH])
        stepSafe(f[0], a + 0.05, 0.4, P2(C + d * 95, lastStep(f[0]).q[1]), 30); stepSafe(f[1], a + 0.5, 0.38, P2(C + d * 140, lastStep(f[1]).q[1]), 30); k.x.to(a + 0.3, a + 1.5, x - d * 52); k.hC.to(a + 0.5, a + 1.6, 172); k.hP.to(a + 0.5, a + 1.6, 292); k.arch.to(a + 0.6, a + 1.6, -30)
        k.headF.to(a + 0.6, a + 1.6, 96); k.headU.to(a + 0.6, a + 1.6, 98); k.tilt.to(a + 0.9, a + 1.6, -0.35); k.blink.to(a + 0.95, a + 1.3, 1); k.tail.to(a + 0.4, a + 1.6, 1.7)
        let b = a + 2.45 // 前移复原
        k.blink.to(b, b + 0.3, 0); k.x.to(b, b + 1.15, x + d * 46); k.hC.to(b, b + 1, 256); k.hP.to(b + 0.1, b + 1.1, 262); k.arch.to(b, b + 0.9, 0); k.headF.to(b, b + 1, 78); k.headU.to(b, b + 1, 112); k.tilt.to(b, b + 0.7, 0); k.tail.to(b, b + 1.2, 1)
        stepSafe(f[2], b + 0.5, 0.36, home(f[2], b + 2), 28); stepSafe(f[3], b + 0.92, 0.36, home(f[3], b + 2), 28); twitch(b + 0.35, 2, 0.6); st("伸展", a, b + 1.35); t = b + 1.35; return self }
    /// 空间不够走弧线，绕着 cx 原地用小步换向。d：从哪一侧转开
    @discardableResult func pivot(_ d0: Double? = nil, _ cx0: Double? = nil, _ name: String = "箱内转身") -> Plan {
        let d = d0 ?? dir, cx = cx0 ?? nook!.x, a = t, k = tr, to = d < 0 ? 0.2 : PI - 0.2, D = 1.9; headTurn(a + 0.1, -d); k.look.to(a + 0.15, a + 0.5, -d * 8).to(a + 1.1, a + 1.6, 0); k.yawC.to(a + 0.3, a + 1.5, to); k.yawP.to(a + 0.55, a + D, to); k.x.to(a + 0.3, a + D, cx - d * 26)
        let e = gait(a + 0.3, a + D, 0.56, 26, pick(d, [.LF, .RH, .RF, .LH], [.RF, .LH, .LF, .RH])); dir = -d; st(name, a, e + 0.1); t = e + 0.1; return self }
    /// 转头：眼先扫过去，眨眼，低头走弧线，再抬起。side 1 朝右 -1 朝左
    func headTurn(_ a: Double, _ side: Double, _ H: Bool = true) { let k = tr; k.ex.to(a - 0.1, a - 0.02, side * 11).to(a + 0.3, a + 0.5, side * 3).to(a + 1, a + 1.3, 0); k.nod.to(a, a + 0.16, 1).to(a + 0.16, a + 0.4, 0); blinkAt(a + 0.02); if H { k.yawH.to(a, a + 0.34, side > 0 ? 0 : PI) } }
    /// 瞥一眼：眼睛快速过去，停一下，快速回来
    @discardableResult func glance(_ a: Double, _ x: Double, _ y: Double, _ d: Double) -> Plan { let k = tr; k.ex.to(a, a + 0.07, x).to(a + d, a + d + 0.1, 0); k.ey.to(a, a + 0.07, y).to(a + d, a + d + 0.1, 0); return self }
    @discardableResult func inspect() -> Plan {
        let a = t, k = tr; glance(a + 0.02, dir * 7, 7, 1.3); k.headU.to(a, a + 0.65, 34).to(a + 1.35, a + 1.9, 112); k.headF.to(a, a + 0.65, 116).to(a + 1.35, a + 1.9, 78); k.hC.to(a, a + 0.65, 236).to(a + 1.35, a + 1.9, 256); k.tilt.to(a + 0.3, a + 0.8, -0.55).to(a + 1.2, a + 1.7, 0)
        twitch(a + 0.7, 1); twitch(a + 1, 0, 0.6); blinkAt(a + 1.3); st("试探", a, a + 1.95, a + 1.95, true); t = a + 1.95; return self }
    @discardableResult func lieDown(_ asleep: Bool = true) -> Plan {
        let w0 = at(.w, t); if w0 > 0.05 { return lieBack(asleep, w0) }
        let a = t, k = tr, d = dir, m = -d, X = nook != nil ? nook!.x - m * (470 - REFX) : fit(k.x.end - d * 72, d, "low"), Z = nook != nil ? 26 : k.z.end, Y = d < 0 ? PI - 0.3 : 0.3; refs.append(Ref(t: a, x: X, z: Z, m: m)); k.z.to(a, a + 1.5, Z); k.yawH.to(a, a + 0.8, d < 0 ? PI : 0)
        for (i, f) in pick(d, [.LH, .RH, .LF, .RF], [.RH, .LH, .RF, .LF]).enumerated() { stepSafe(f, a + 0.1 + Double(i) * 0.3, 0.34, refFoot(f, X, m, Z), 24) }
        k.x.to(a, a + 1.5, X); k.yawC.to(a, a + 1.3, Y); k.yawP.to(a, a + 1.3, Y); k.hP.to(a + 0.35, a + 1.75, REST.hP); k.hC.to(a + 0.65, a + 1.95, REST.hC); k.headF.to(a + 0.3, a + 1.6, 62); k.headU.to(a + 0.5, a + 1.7, REST.headU); k.tail.to(a, a + 1.6, 0); k.tailIn.to(a + 1.3, a + 2.1, 0)
        k.w.to(a + 0.5, a + 2.1, 1); k.h.to(a + 0.8, a + 1.4, 0.5); if !asleep { k.blink.to(a + 1.5, a + 2.2, 0.3); st("趴下", a, a + 2.2); t = a + 2.2; awake = false; return self }
        k.h.to(a + 2.1, a + 3.3, 0); k.blink.to(a + 1.5, a + 1.9, 0.55).to(a + 2.0, a + 2.2, 0.15).to(a + 2.5, a + 3.1, 1); st("趴下", a, a + 2.1, a + 2.1); st("入睡", a + 2.1, a + 3.4); t = a + 3.4; awake = false; return self }
    /// 起身到一半又趴回去：沿用同一个趴姿位置，已经到位的脚不动，剩得越少越快
    @discardableResult func lieBack(_ asleep: Bool, _ w0: Double) -> Plan {
        let a = t, k = tr, r = refs[refs.count - 1], S = lerp(1, 0.4, w0), Y = r.m > 0 ? PI - 0.3 : 0.3; dir = -r.m; var i = 0.0
        for f in pick(-r.m, [.LH, .RH, .LF, .RF], [.RH, .LH, .RF, .LF]) { let q = refFoot(f, r.x, r.m, r.z), c = lastStep(f).q; if Foundation.hypot(q[0] - c[0], q[1] - c[1]) > 4 { stepSafe(f, a + 0.03 + i * 0.22, 0.28, q, 20); i += 1 } }
        let E = max(a + 1.7 * S, a + 0.5 + i * 0.22), F = lerp(a, E, 0.85); for (n, v) in [(Ch.x, r.x), (.z, r.z), (.yawC, Y), (.yawP, Y), (.yawH, r.m > 0 ? PI : 0), (.headF, 62), (.headU, REST.headU), (.tail, 0), (.tailIn, 0), (.tilt, 0), (.look, 0), (.h, 0.5)] { k[n].to(a, F, v) }
        k.hP.to(a, F, REST.hP); k.hC.to(a + 0.12 * S, E, REST.hC); k.w.to(a, E, 1)
        if !asleep { k.blink.to(E - 0.3, E + 0.1, 0.3); st("趴下", a, E); t = E } else { k.blink.to(a + 0.4 * S, E, 0.55).to(E + 0.2, E + 0.8, 1); k.h.to(E, E + 1.1, 0); st("趴下", a, E); st("入睡", E, E + 1.2); t = E + 1.2 }
        awake = false; down = true; return self }
}
/// 从现在的偏差和速度接到目标，一路要晃多远：挑接手时刻时比省力用
func blendCost(_ x: Double, _ v: Double, _ half: Double) -> Double {
    let y = 1.386 / half; func F(_ t: Double) -> Double { -exp(-y * t) * (t * v * y + x * y * (y * t + 2) + v) / (y * y) }
    let I = (2 * x * y + v) / (y * y), t = -x / or(v + x * y, 1e-9); return t > 0 ? abs(I + F(t)) + abs(F(t)) : abs(I) }
