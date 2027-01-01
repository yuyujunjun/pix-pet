// 没人叫他时的小动静，和一下子的反射，各是什么样子。从 anim/idle.js 搬来。什么时候来一下由身体定，这里只照给的时刻叠上去。
import Foundation
/// 趴姿的变体：[重心前后, 高矮, 前爪一伸一收, 后脚前后, 尾巴放开]。0 就是认可的原样；4、5 是生气用的，绷着
let REPOSE: [[Double]] = [[0, 0, 0, 0, 0], [-0.9, -0.5, 0.9, 0.8, 1], [0.95, 0.3, -0.6, -0.6, 0], [0.15, -1, 0.4, 0.3, 1], [-0.7, 0.9, -0.9, -0.8, 0], [0.8, 0.75, 0.5, 0.5, 1]]
extension Plan {
    // 四只脚依次挪一点，一前一后来回，不会越走越远。s：1 往前 -1 往后，D 挪多远。返回用掉的秒数
    @discardableResult func scoot(_ a: Double, _ s: Double, _ D: Double) -> Double {
        let d = dir
        let q = s * d * D
        let g = goal!
        let N = d < 0 ? "L" : "R"
        let F = d < 0 ? "R" : "L"
        anew(a)
        t = a
        var e = a
        for f in s > 0 ? [Foot(N + "F"), Foot(F + "H"), Foot(F + "F"), Foot(N + "H")] : [Foot(N + "H"), Foot(F + "F"), Foot(F + "H"), Foot(N + "F")] {
            let o = lastStep(f).q
            e = stepSafe(f, e - (e > a ? 0.06 : 0), 0.24, P2(o[0] + q, o[1]), 15)
        }
        tr.x.to(a, e, g.x + q)
        tr.hC.to(a, a + 0.4, g.hC - 5).to(a + 0.5, e, g.hC)
        goalNow()
        moveTill = e
        return e - a
    }
    // 趴着、坐着换一种变体：重心、高矮、前爪、后脚一起变。was 现在是哪种，r 0～1 挑哪种，s 坐着时前爪往哪边挪。按情绪挑，快慢强弱照 manner。返回 [换成哪种, 用掉的秒数]
    @discardableResult func shift(_ a: Double, _ was: Int, _ r: Double, _ s: Double) -> (i: Int, D: Double) {
        let p = self
        let k = tr
        let lo = s == 0
        let m = p.mood ?? Mood()
        let q = p.manner()
        let sour = m.joy < -0.25 || m.fear > 0.4
        let soft = m.sleepy > 0.3 || m.joy > 0.35
        let S = clamp(q.k, 0.75, 1.25)
        let pool = (sour ? [2, 4, 5] : soft ? [0, 1, 3] : [0, 1, 2, 3]).filter { $0 != was }
        let i = pool[Int(r * Double(pool.count))]
        let z = REPOSE[i]
        let D = (sour ? 0.7 : 1.05) / clamp(q.v, 0.7, 1.4)
        func to(_ n: Ch, _ u: Double, _ w: Double, _ v: Double) {
            k[n].to(a + D * u, a + D * w, v)
        }
        to(.vs, 0, 0.4, clamp(k.vs.end * 0.4 + 0.8, 0, 1.1))
        to(.vs, 0.45, 1.1, z[1] * S)
        to(.va, 0.12, 0.95, z[0] * S)
        to(.vh, 0.3, 0.8, z[3] * S)
        to(.vl, 0.5, 0.72, 1)
        to(.vb, 0.55, 1.05, z[2] * S)
        to(.vl, 0.8, 1.12, 0)
        if lo && abs(k.tailF.end - z[4]) > 0.01 {
            k.tailF.to(a + D * 0.3, a + D * 0.3 + 0.7, z[4])
        }
        // 先撑起一点，重心挪过去，后脚、前爪先后跟上，再沉下去
        p.lay(.hdy, a, [[D * 0.35, 7], [D * 1.15, -6], [D * 1.6, 0]]).lay(.tip, a, [[D * 0.6, 0], [D * 0.9, 0.7], [D * 1.8, 0]])
        if sour {
            p.lay(.lash, a, [[0.2, 0.5, out], [D + 0.3, 0.4], [D + 0.9, 0]])
        } else if p.at(.blink, a) < 0.1 {
            p.lay(.blink, a, [[D * 0.4, 0], [D * 0.4 + 0.08, 0.9], [D * 0.4 + 0.14, 0.9], [D * 0.4 + 0.26, 0]])
        }
        if s != 0 {
            let d = p.dir
            let N = d < 0 ? "L" : "R"
            let F = d < 0 ? "R" : "L"
            p.t = a
            var e = a + 0.1
            for f in z[0] > 0 ? [Foot(N + "F"), Foot(F + "F")] : [Foot(F + "F"), Foot(N + "F")] {
                let o = p.lastStep(f).q
                e = p.stepSafe(f, e, 0.24, P2(o[0] + s * d * (f[0] == N ? 13 : 7), o[1]), 18) + 0.08
            }
            p.goalNow()
            p.moveTill = e
        }
        return (i, D)
    }
    // 变体收干净，回到标准样子
    func square(_ t: Double) {
        for n in [Ch.va, .vs, .vb, .vh] {
            tr[n].to(t, t + 0.02, 0)
        }
    }
    // 脸往里再蹭一点。搭在沿上的：尾巴尖晃一下，垂着的脚抽一下
    func nuzzle(_ t: Double) {
        lay(.hdy, t, [[0.35, 5], [0.8, -7], [1.15, -2], [1.6, -8], [3.4, 0]]).lay(.roll, t, [[0.4, -3], [0.9, 4], [1.6, 3], [3.4, 0]]).lay(.nose, t, [[1.7, 0], [1.76, 1], [2.1, 1], [2.2, 0]])
        twitch(t + 0.5, 1, 0.5, t)
        if bed() {
            lay(.tip, t, [[0.6, 0], [1, 0.9], [1.5, 0.1], [1.9, 0.8], [2.6, 0]])
            for n in OVER {
                if goal[n] != 0 {
                    lay(n, t, [[2, 0], [2.12, -0.12], [2.3, 0], [2.42, -0.08], [2.7, 0]])
                }
            }
        }
    }
    /// 反射：side 在哪边，pose 什么姿势。闲着时的几样在这里，听见、惊、眨眼、被碰在 Drive.swift 的 reflex。睡着能不能做由身体判断
    func react(_ kind: String, _ t: Double, _ q: Reflex, _ pose: String) {
        func tail(_ n: Ch, _ k: Double, _ D: Double) {
            if goal.pose != "stand" { lay(.tailF, t, [[0.4, 1], [D, 1], [D + 0.6, 0]]) }
            lay(n, t, [[0.12, k, out], [D - 0.1, k], [D + 0.2, 0]])
        }
        switch kind {
        case "ear", "ear-turn": reflex("hear", t, q, pose)
        case "tail-flick": tail(.lash, 0.7, 0.8)
        case "tail-tip": tail(.tip, 1, 1.1)
        case "ear-twitch": twitch(t + 0.06, truthy(q.side) ? (q.side! > 0 ? 0 : 1) : 2, 0.8, t)
        case "look":
            let s = or(q.side, dir)
            lay(.ex, t, [[0.08, s * 10, out], [0.6, s * 10], [0.75, 0]]).lay(.gx, t, [[0.08, 0], [0.3, s * 12], [0.6, s * 12], [1, 0]])
        case "slow-blink": lids(t, 1)
        case "head-tilt":
            let r = or(q.side, 1) * dir * 13
            lay(.roll, t, [[0.32, r], [1.1, r], [1.6, 0]]).lay(.hdy, t, [[0.12, 6, out], [1.1, 6], [1.6, 0]])
        case "deep-breath": lay(.hdy, t, [[1.1, 9], [1.5, 9], [2.8, 0]])
        case "dream-paw":
            twitch(t + 0.06, 1, 0.8, t)
            lay(.jig, t, [[0.12, 0.8], [0.6, 0.7], [0.8, 0]])
        case "blank": lay(.squint, t, [[0.8, 0.3], [4.5, 0.3], [5.5, 0]]).lay(.pup, t, [[0.8, 0.5], [4.5, 0.5], [5.5, 0]])
        case "nose-twitch": lay(.nose, t, [[0.05, 1], [0.5, 1], [0.6, 0]])
        case "eye-open": looks.append(Look(.drowsy, a: t, e: t + 1.2))
        default: reflex(kind, t, q, pose)
        }
    }
}
