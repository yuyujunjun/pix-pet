// 大脑词汇（Behavior/VOCABULARY.md）里动作库没有的动作。写法和动作库一样：只排轨道，接手、打断、锁定由 Life 统一管。
// q { k, v, side, at 目标的世界 x 或 nil }，都由身体算好给。
import Foundation
private func chestX(_ g: Goal) -> Double { (g.pose == "sit" ? 88 : 148) * cos(0.3) } // 胸在身体中心前面多远
/// 停留的样子。每种是相对标准姿势的增量，f 朝前、u 朝上：前胸高 c、胯高 p、重心 x、尾巴 tail（站）/ tailF（坐趴放开多少）、头 hdx hdy、歪头 roll、转头 gx（朝前为正）、两只耳朵 ea eb、尾尖 tip。0 是标准样子
struct Stay { var c = 0.0, p = 0.0, x = 0.0, tail = 0.0, tailF = 0.0, hdx = 0.0, hdy = 0.0, roll = 0.0, gx = 0.0, ea = 0.0, eb = 0.0, tip = 0.0 }
let STAYS: [String: [Stay]] = [
    "stand": [Stay(), Stay(c: 10, p: -38, x: -24, tail: -0.72, hdy: -14, roll: 7, gx: -12, ea: 0.1, eb: 0.45, tip: 0.4), Stay(c: 6, p: 4, x: 20, tail: 0.75, hdx: 22, hdy: 24, roll: -5, gx: 10, ea: -0.35, eb: -0.35, tip: 0.2), Stay(c: -40, p: 2, x: 12, tail: -0.3, hdx: 26, hdy: -34, roll: -7, ea: -0.2, eb: 0.1, tip: 1)],
    "sit": [Stay(), Stay(c: 14, hdx: -8, hdy: 26, roll: -4, gx: -14, ea: -0.3, eb: -0.3), Stay(c: -30, x: 10, tailF: 1, hdx: 20, hdy: -28, roll: 10, ea: 0.15, eb: 0.4, tip: 0.9), Stay(c: -8, x: -12, tailF: 1, hdx: -20, hdy: -4, roll: -12, gx: 18, ea: 0.5, eb: -0.2, tip: 0.3)],
    "lie": [Stay(), Stay(tailF: 1, hdx: 16, hdy: -30, roll: 7, ea: 0.2, eb: 0.35, tip: 0.8), Stay(tailF: 0, hdx: 4, hdy: 32, roll: -5, gx: 12, ea: -0.35, eb: -0.35), Stay(tailF: 1, hdx: -14, hdy: 6, roll: -13, gx: -18, ea: 0.45, eb: -0.2, tip: 0.5)]]
/// 这个姿势算哪一类停留
func stayKind(_ pose: String) -> String { pose == "stand" || pose == "sit" ? pose : "lie" }
extension Plan {
    /// 换成停着的第 i 种样子，从 t 起用 D 秒，返回做完的时刻
    @discardableResult func stay(_ i: Int, _ t: Double, _ D: Double = 1, _ skip: [Ch] = []) -> Double {
        let g = goal!, kind = stayKind(g.pose), z = STAYS[kind]![i], S = clamp(manner().k, 0.75, 1.2), d = dir
        stI = i; stK = kind
        func go(_ n: Ch, _ v: Double, _ a: Double, _ b: Double) { if !skip.contains(n) && abs(tr[n].end - v) > 0.004 { tr[n].to(t + D * a, t + D * b, v) } }
        // 眼睛和头先，重心随后，尾巴最后
        go(.gx, d * (z.gx * S), 0, 0.5); go(.hdy, g[.hdy] + z.hdy * S, 0.06, 0.62); go(.hdx, g[.hdx] + z.hdx * S, 0.1, 0.66); go(.roll, z.roll * S, 0.12, 0.72)
        go(.flatA, z.ea * S, 0.02, 0.22); go(.flatB, z.eb * S, 0.1, 0.32); go(.tip, z.tip * S, 0.7, 1.2)
        if kind != "lie" { go(.x, g.x + d * (z.x * S), 0.15, 0.9); go(.hC, g.hC + z.c * S, 0.2, 0.9); go(.hP, g.hP + z.p * S, 0.25, 1) }
        if kind == "stand" { go(.tail, max(0, 1 + z.tail * S), 0.3, 1.25) } else { go(.tailF, max(g[.tailF], z.tailF), 0.3, 1.15) }
        return t + D * 1.25
    }
    // 停下来，像什么也没发生：头抬高，左右各看一次
    @discardableResult func glimpse() -> Plan {
        let a = t
        let d = dir
        tw(a, 0.05, d > 0 ? 0 : 1, 0.8)
        key(.ex, a, [[0.06, -d * 11, out], [0.6, -d * 4], [0.84, -d * 4], [0.92, d * 11, out], [1.45, d * 4], [1.7, 0]])
        key(.ey, a, [[0.08, -4, out], [1.4, -3], [1.7, 0]])
        key(.gx, a, [[0.05, 0], [0.32, -d * 22], [0.84, -d * 22], [1.16, d * 23], [1.45, d * 23], [1.8, 0]])
        key(.hdy, a, [[0.12, 14, out], [0.32, 27], [0.84, 25], [1, 15], [1.2, 27], [1.45, 25], [1.8, 0]])
        key(.roll, a, [[0.32, 3], [0.84, 3], [1.2, -4], [1.45, -4], [1.8, 0]])
        bl(a, 0.86)
        tw(a, 1, 2, 0.5)
        return done("四处看一眼", a, 1.8)
    }
    // 身体不动，头跟着它。看哪里由注意通道给；没有注意时看向目标那边
    @discardableResult func track(_ q: Ask, _ D: Double = 2.4) -> Plan {
        let a = t
        let s = q.at.map { or(sign($0 - goal.x), dir) } ?? dir
        let kind = stayKind(goal.pose)
        // 第几种样子，-1 是睡着、摊着，不换
        let st = goal.pose != "sleep" && goal.pose != "flat" ? (stK == kind ? stI + 1 : 1) % STAYS[kind]!.count : -1
        let z = st < 0 ? Stay() : STAYS[kind]![st]
        let w = truthy(q.k) ? clamp(q.k!, 0.75, 1.2) : 1.0
        // 每看一次换一种站法、坐法、趴法，看完留在那里，下一次从那里接
        for (e, m) in [(Ch.flatA, z.ea), (Ch.flatB, z.eb)] {
            key(e, a, [[0.1, 0.5, out], [0.3, -0.3], [D - 0.8, -0.3], [D, m * w]])
        }
        key(.pup, a, [[0.3, 0.75], [D - 0.5, 0.7], [D, 0]])
        if st < 0 {
            key(.hdx, a, [[0.35, 16], [D - 0.5, 14], [D, 0]])
            key(.hdy, a, [[0.1, 10, out], [0.4, 4], [D - 0.5, 6], [D, 0]])
            key(.tip, a, [[0.3, 0], [0.7, 0.7], [D - 0.4, 0.7], [D, 0]])
        } else {
            stay(st, a, 1 / (mod?.v ?? 1), [.gx, .flatA, .flatB])
        }
        if mind == nil {
            key(.ex, a, [[0.07, s * 10, out], [D - 0.5, s * 9], [D - 0.3, 0]])
            key(.ey, a, [[0.07, 0, out], [D - 0.5, 0], [D - 0.3, 0]])
            key(.gx, a, [[0.1, 0], [0.4, s * 18], [D - 0.5, s * 18], [D, 0]])
        }
        return done("盯着看", a, D)
    }
    // 盯着什么也没有的地方：脖子拉直，瞳孔放大，连尾巴都停住
    @discardableResult func stare() -> Plan {
        let a = t
        let d = dir
        ears(a, [[0.09, 0.6, out], [0.35, -0.35], [2.3, -0.35], [2.8, 0]])
        key(.hdy, a, [[0.3, 30, out], [2.3, 28], [2.8, 0]])
        key(.hdx, a, [[0.35, 20], [2.3, 22], [2.8, 0]])
        key(.pup, a, [[0.35, 1], [2.3, 1], [2.8, 0]])
        key(.ex, a, [[0.08, d * 9, out], [2.3, d * 9], [2.45, 0]])
        key(.ey, a, [[0.08, -6, out], [2.3, -6], [2.45, 0]])
        key(.gx, a, [[0.12, 0], [0.4, d * 14], [2.3, d * 14], [2.8, 0]])
        if goal.pose == "stand" {
            key(.tail, a, [[0.4, 0.8], [2.3, 0.8], [2.8, 1]])
        }
        bl(a, 2.38)
        return done("盯着一处不动", a, 2.8)
    }
    // 看着你：脸转正，两耳朝前，慢慢眨一次眼
    @discardableResult func lookYou() -> Plan {
        let a = t
        let D = 2.6
        see(a, 2.2)
        ears(a, [[0.1, 0.5, out], [0.32, -0.25], [2, -0.2], [2.5, 0]])
        key(.pup, a, [[0.12, 0], [0.45, 0.95], [2.1, 0.9], [2.6, 0]])
        key(.hdy, a, [[0.14, 16, out], [0.5, 8], [2.1, 8], [2.6, 0]])
        key(.roll, a, [[0.5, 0], [1, -4], [2.1, -4], [2.6, 0]])
        key(.squint, a, [[0.6, 0], [0.95, 0.2], [1.9, 0.1], [2.3, 0]])
        key(.blink, a, [[0.95, 0], [1.25, 1], [1.4, 1], [1.75, 0]])
        return done("看着你", a, D)
    }
    // 眼皮慢慢合上、停一下、慢慢睁开，n 回。本来就半闭着的从那里合起
    @discardableResult func lids(_ T: Double, _ n: Double) -> Plan {
        let o = 1 - at(.blink, T)
        let L = (0..<Int(n)).map { i in Double(i) * 1.75 }
        lay(.blink, T, L.flatMap { t -> [[Double]] in [[t + 0.01, 0], [t + 0.55, o], [t + 0.85, o], [t + 1.45, 0]] })
        return lay(.squint, T, L.flatMap { t -> [[Double]] in [[t + 0.35, 0.4], [t + 1.1, 0.4], [t + 1.6, 0]] })
    }
    // 看着你慢慢眨两回眼。身子和手头的事都不动，眼睛一直在你身上
    @discardableResult func slowBlink(_ T: Double) -> Double {
        see(T, 3.9)
        lids(T + 0.5, 2)
        return 4.1
    }
    // 从里面探出头：先只有耳朵，再到眼睛，左右瞄
    @discardableResult func peekOut() -> Plan {
        let a = t
        let d = dir
        let up = goal.pose == "stand"
        let g = goal!
        if up {
            key(.hC, a, [[0.35, 206], [0.8, 206], [1.3, g.hC - 14], [2.8, g.hC - 14], [3.3, g.hC]])
            key(.headU, a, [[0.35, 58], [0.8, 58], [1.3, 100], [2.8, 100], [3.3, 112]])
        }
        key(.hdy, a, [[0.3, -46], [0.8, -46], [1.25, 16], [1.6, 8], [2.8, 10], [3.3, 0]])
        key(.pup, a, [[0.5, 1], [2.6, 0.8], [3.2, 0]])
        ears(a, [[0.2, 0.7], [0.7, 0.5], [1.1, -0.35], [2.8, -0.2], [3.3, 0]])
        key(.ex, a, [[0.5, 0], [0.58, -d * 10], [1.6, -d * 10], [1.68, d * 11], [2.6, d * 11], [2.8, 0]])
        key(.ey, a, [[0.4, -8], [1.2, -8], [1.6, 0]])
        key(.gx, a, [[1.1, 0], [1.4, -d * 14], [1.7, -d * 14], [2, d * 18], [2.6, d * 18], [3.2, 0]])
        tw(a, 1.7, 1, 0.7)
        return done("探头", a, 3.3)
    }
    // 沿有多高（离地）：四面围着的按它自己的几何，窝用 rim 或登记过的沿
    @discardableResult func rimH(_ o: Ask = Ask()) -> Double {
        if let b = nook {
            return b.H - K * (b.zf - tr.z.end)
        }
        return o.rim ?? rims.first?.h ?? 46
    }
    // 趴在箱里、窝里：先往下一缩，两只前爪一先一后搭上沿，撑起来左右看，再松爪趴回去
    @discardableResult func rimPeek(_ o: Ask = Ask()) -> Plan {
        unfold()
        let a = t
        let d = dir
        let h = rimH(o)
        let T = 2.7 + clamp(or(o.hold, 0), 0, 12)
        let s = (or(o.side, d)) * d
        key(.rise, a, [[0.16, 0], [0.62, 1.1, out], [0.85, 1], [T, 1], [T + 0.6, 0]])
        key(.hdy, a, [[0.17, -20], [0.6, 46, out], [0.85, 38], [T, 36], [T + 0.6, 0]])
        key(.hdx, a, [[0.17, -8], [0.62, 26, out], [1.2, 20], [T, 24], [T + 0.6, 0]])
        frame("n", 0)
        frame("f", 0)
        key(.n0, a, [[0.12, 0], [0.36, 1], [T + 0.02, 1], [T + 0.36, 0]])
        key(.nx, a, [[0.02, 30], [0.4, 58], [0.56, 74, inn], [T, 74], [T + 0.3, 40]])
        key(.ny, a, [[0.02, 50], [0.38, h + 84], [0.56, h + 50, inn], [T, h + 50], [T + 0.16, h + 62], [T + 0.36, 50]])
        key(.nr, a, [[0.3, 20], [0.56, -8], [T, -8], [T + 0.3, 0]])
        key(.f0, a, [[0.24, 0], [0.46, 1], [T + 0.1, 1], [T + 0.44, 0]])
        key(.fx, a, [[0.02, 120], [0.5, 172], [0.66, 184, inn], [T + 0.08, 184], [T + 0.4, 130]])
        key(.fy, a, [[0.02, 50], [0.48, h + 84], [0.66, h + 52, inn], [T + 0.08, h + 52], [T + 0.24, h + 60], [T + 0.44, 50]])
        key(.fr, a, [[0.4, 20], [0.66, -8], [T, -8], [T + 0.4, 0]])
        ears(a, [[0.15, 0.4], [0.6, -0.3], [T, -0.2], [T + 0.5, 0]])
        key(.pup, a, [[0.6, 0.9], [T, 0.7], [T + 0.6, 0]])
        key(.ex, a, [[0.12, s * d * 9], [1.35, s * d * 9], [1.43, -s * d * 10], [2.3, -s * d * 10], [2.4, 0]])
        key(.gx, a, [[0.3, 0], [0.7, s * d * 15], [1.35, s * d * 15], [1.75, -s * d * 15], [2.3, -s * d * 15], [2.7, 0]])
        key(.roll, a, [[1.4, 0], [1.75, 6], [T, 4], [T + 0.5, 0]])
        blinkAt(a + 1.36)
        tw(a, 1.9, 1, 0.6)
        return done("扒着沿往外看", a, T + 0.75)
    }
    // 缩下去，只剩眼睛和耳朵在沿上面，眼睛左右转，再慢慢探回来。不在箱里就压到最低
    @discardableResult func duck(_ o: Ask = Ask()) -> Plan {
        unfold(0.3)
        let a = t
        let d = dir
        let D = nook != nil ? max(60, 277 - rimH(o)) : 74.0
        let T = 2.5 + clamp(or(o.hold, 0), 0, 20)
        let s = (or(o.side, d)) * d
        key(.hdy, a, [[0.1, 10, out], [0.3, 0]])
        key(.low, a, [[0.09, 0], [0.36, D * 1.05, out], [0.52, D], [T, D], [T + 0.32, D * 0.55], [T + 0.6, D * 0.5], [T + 1.05, 0]])
        ears(a, [[0.1, 0.8, out], [0.36, 0.7], [0.62, -0.25], [T, -0.2], [T + 0.5, 0]])
        key(.pup, a, [[0.2, 1, out], [T, 0.9], [T + 0.9, 0]])
        key(.ex, a, [[0.6, 0], [0.68, s * d * 11], [1.3, s * d * 11], [1.38, -s * d * 11], [2, -s * d * 11], [2.1, 0]])
        key(.ey, a, [[0.5, -6], [T, -6], [T + 0.6, 0]])
        key(.lash, a, [[0.6, 0], [0.9, 0.3], [T, 0.3], [T + 0.3, 0]])
        blinkAt(a + 1.32)
        tw(a, 1.05, 0, 0.8)
        tw(a, 2.05, 1, 0.8)
        return done("缩下去只露眼睛", a, T + 1.15)
    }
    // 在里面半起身，小步转半圈，换个方向趴下
    @discardableResult func resettle() -> Plan {
        let was = goal.pose == "loaf" ? "loaf" : "lie"
        go("stand", 1.15)
        pivot(dir, nook != nil ? nook!.x : tr.x.end + dir * 26)
        goalNow()
        let a = t
        key(.hdy, a, [[0.25, -22], [0.6, -26], [0.95, 0]])
        t = a + 0.3
        flip = t + 0.1
        go(was, 1.35)
        return self
    }
    // 站着转半圈，身子还弯着就顺势窝下去，团成一圈
    @discardableResult func curlUp() -> Plan {
        pivot(dir, nook != nil ? nook!.x : tr.x.end + dir * 26)
        t -= 0.75 // 最后两步还没踩稳就开始往下窝，不站着愣一下
        moveTill = t
        goalNow()
        let a = t
        flip = t + 0.1
        go("donut", 1.9)
        key(.blink, a, [[1.3, 0], [1.9, 0.55], [2.1, 0.4], [2.8, 1]])
        t = max(t, a + 2.8)
        return self
    }
    // 低头闻：眼先看，头压到最低，鼻子一抽一抽，抬头想一下
    @discardableResult func sniff() -> Plan {
        let a = t
        let d = dir
        let g = goal!
        var y: [[Double]] = [[0.12, 8, out], [0.6, -52]]
        var f: [[Double]] = [[0.12, 0], [0.6, 26]]
        for i in stride(from: 0, to: 5, by: 1) {
            let t = 0.72 + Double(i) * 0.3
            y.append([t, -60]); y.append([t + 0.16, -48])
            f.append([t, 34]); f.append([t + 0.16, 22])
        }
        y.append([2.35, -44]); y.append([2.9, 0])
        f.append([2.4, 12]); f.append([2.9, 0])
        if g.pose == "stand" {
            key(.hC, a, [[0.1, g.hC], [0.62, 214], [2.3, 216], [2.95, g.hC]])
            key(.headU, a, [[0.08, 112], [0.62, 22], [2.3, 24], [2.95, 112]])
            key(.headF, a, [[0.08, 78], [0.62, 112], [2.3, 112], [2.95, 78]])
            key(.x, a, [[0.1, g.x], [0.65, g.x + d * 16], [2.3, g.x + d * 16], [2.95, g.x]])
            key(.tail, a, [[0.5, 1.25], [2.3, 1.25], [2.9, 1]])
        } else if g.pose == "sit" {
            lean(a, [[0.1, 0], [0.65, 46], [2.3, 46], [2.95, 0]])
            key(.hC, a, [[0.1, g.hC], [0.65, 246], [2.3, 248], [2.95, g.hC]])
        }
        key(.hdy, a, y)
        key(.hdx, a, f)
        key(.nose, a, [[0.62, 0], [0.7, 1], [2.25, 1], [2.35, 0]])
        key(.ey, a, [[0.07, 9, out], [2.3, 9], [2.45, 0]])
        key(.ex, a, [[0.07, d * 6, out], [2.3, d * 6], [2.45, 0]])
        key(.pup, a, [[0.5, 0.5], [2.2, 0.5], [2.7, 0]])
        ears(a, [[0.5, -0.3], [2.3, -0.25], [2.8, 0]])
        tw(a, 1.3, 0, 0.6)
        bl(a, 2.4)
        return done("低头闻", a, 3)
    }
    // 伸长脖子嗅，爪子不动
    @discardableResult func nose(_ q: Ask) -> Plan {
        let on = q.at != nil
        let lo = isLow()
        if on {
            backOff(q, 150, 230).planted()
        }
        // 有东西：鼻尖凑到它跟前停住，跟着它；没有就往那边伸一伸
        let a = t
        let d = dir
        let s = on ? 1.0 : truthy(q.side) ? q.side! * d : 1.0
        let B = on ? 0.0 : 34.0
        var x: [[Double]] = [[0.12, -8, out], [0.6, B * s]]
        var y: [[Double]] = [[0.12, 10, out], [0.6, on ? 0 : -8]]
        for i in stride(from: 0, to: 4, by: 1) {
            let t = 0.75 + Double(i) * 0.34
            x.append([t, (B + 9) * s]); x.append([t + 0.18, B * s])
            y.append([t, on ? -4 : -14]); y.append([t + 0.18, on ? 3 : -4])
        }
        x.append([2.6, 0])
        y.append([2.6, 0])
        key(.hdx, a, x)
        key(.hdy, a, y)
        key(.nose, a, [[0.55, 0], [0.62, 1], [2.1, 1], [2.2, 0]])
        key(.ex, a, [[0.07, s * d * 10, out], [2.1, s * d * 9], [2.25, 0]])
        key(.gx, a, [[0.1, 0], [0.5, s * d * 15], [2.1, s * d * 15], [2.6, 0]])
        key(.pup, a, [[0.4, 0.6], [2.1, 0.6], [2.5, 0]])
        key(.roll, a, [[0.6, -4 * s], [2, 5 * s], [2.6, 0]])
        ears(a, [[0.1, 0.5, out], [0.4, -0.35], [2.1, -0.3], [2.6, 0]])
        if on && lo {
            bringMouth(a, q.with { $0.at = q.at! - d * 14; $0.h = (q.h ?? 40) - 27 }, 0.7, 0.1, 2.1, 95, 2.6)
        } else if on {
            sipAt(a, q.with { $0.at = q.at! - d * 14; $0.tongue = -1 }, [[0.12, 0], [0.7, 1], [2.1, 1], [2.65, 0]])
        } else if goal.pose == "stand" {
            key(.x, a, [[0.12, goal.x], [0.65, goal.x + d * 14 * max(0, s)], [2.1, goal.x + d * 14 * max(0, s)], [2.6, goal.x]])
        }
        return done("伸脖子嗅", a, 2.7)
    }
    // 目标离胸口多远，爪子够得到的范围内
    @discardableResult func paw0(_ q: Ask, _ lo: Double, _ hi: Double, _ d0: Double) -> Double {
        return q.at.map { clamp(dir * ($0 - goal.x) - chestX(goal) - 46, lo, hi) } ?? d0
    }
    // 慢慢伸爪轻点一下就缩回
    @discardableResult func touchPaw(_ q: Ask) -> Plan {
        unfold()
        let a = t
        let d = dir
        let X = paw0(q, 130, 218, 190)
        key(.ex, a, [[0.07, d * 9, out], [1.7, d * 9], [1.9, 0]])
        key(.ey, a, [[0.07, 8, out], [1.7, 8], [1.9, 0]])
        key(.gx, a, [[0.1, 0], [0.45, d * 14], [1.6, d * 14], [2.1, 0]])
        key(.pup, a, [[0.4, 0.7], [1.4, 0.7], [2, 0]])
        key(.hdy, a, [[0.14, 8, out], [0.6, -14], [1.1, -20], [1.32, 14, out], [2.2, 0]])
        key(.hdx, a, [[0.6, 14], [1.1, 20], [1.3, -16, out], [2.2, 0]])
        key(.roll, a, [[0.6, -5], [1.1, 4], [2, 0]])
        ears(a, [[0.1, 0.4, out], [0.35, -0.2], [1.12, -0.2], [1.26, 0.8, out], [1.7, 0]])
        frame("n", 0)
        key(.n0, a, [[0.12, 0], [0.5, 1], [1.5, 1], [2, 0]])
        key(.nx, a, [[0.02, 90], [0.7, X - 40], [1.1, X], [1.3, X - 80, out], [1.9, 90]])
        key(.ny, a, [[0.02, 90], [0.5, 150], [0.8, 136], [1.1, 70], [1.18, 74], [1.32, 150, out], [1.9, 90]])
        key(.nr, a, [[0.5, 26], [1.1, -6], [1.3, 34], [1.9, 0]])
        if goal.pose == "stand" {
            key(.hC, a, [[0.6, 238], [1.2, 236], [2, goal.hC]])
        }
        return done("伸爪碰碰", a, 2.2)
    }
    // 踩奶：趴着，两只前爪轮流慢慢踩，一只踩下去另一只才抬。抬起时张开爪子往前够一点，踩下去陷进去一点，肩膀跟着一边一边地起伏。hold 踩几秒
    @discardableResult func knead(_ q: Ask) -> Plan {
        let a = t
        let n = max(2, jsRound((q.hold ?? 6.0) / 1.4))
        let T = 0.5 + n * 1.4
        var P: [[[Double]]] = [[], []], X: [[[Double]]] = [[], []] // 近、远
        var pad: [[Double]] = [[0.3, 0]]
        var rise: [[Double]] = [[0.45, 0.3]]
        var roll: [[Double]] = [[0.45, 0]]
        var va: [[Double]] = [[0.45, 0.3]]
        for i in stride(from: 0, to: Int(2 * n), by: 1) {
            let t = 0.5 + Double(i) * 0.7
            let k = i % 2
            let s = i % 2 != 0 ? -1.0 : 1.0
            let x0 = i % 2 != 0 ? 208.0 : 132.0
            let e = 1 + 0.12 * sin(Double(i) * 2.4)
            P[k].append([t, 22]); P[k].append([t + 0.3, 40 + 36 * e]); P[k].append([t + 0.62, 22, inn])
            X[k].append([t, x0]); X[k].append([t + 0.32, x0 + 22]); X[k].append([t + 0.62, x0 + 6]); X[k].append([t + 0.7, x0])
            pad.append([t + 0.28, 0.9]); pad.append([t + 0.66, 0.25])
            rise.append([t + 0.3, 0.1]); rise.append([t + 0.66, 0.35])
            // 肩胛只轻轻起伏，高了会在头后面拱出一个包
            roll.append([t + 0.34, 2.6 * s]); roll.append([t + 0.7, 0])
            va.append([t + 0.3, 0.15]); va.append([t + 0.66, 0.5])
        }
        for (i, k) in ["n", "f"].enumerated() {
            frame(k, 0)
            key(Ch(k + "0"), a, [[0.05, 0], [0.45, 1], [T, 1], [T + 0.4, 0]])
            key(Ch(k + "x"), a, join([[0.02, X[i][3][1]]], X[i]))
            key(Ch(k + "y"), a, join([[0.02, 40]], P[i], [[T + 0.3, 40]]))
        }
        key(.pad, a, join(pad, [[T + 0.2, 0]]))
        key(.rise, a, join(rise, [[T + 0.5, 0]]))
        key(.roll, a, join(roll, [[T + 0.4, 0]]))
        key(.va, a, join(va, [[T + 0.5, 0]]))
        key(.blink, a, [[0.5, 0.66], [T, 0.66], [T + 0.4, 0.5]])
        key(.hdy, a, [[0.5, -8], [T, -8], [T + 0.4, 0]])
        key(.hdx, a, [[0.5, -6], [T, -6], [T + 0.4, 0]])
        ears(a, [[0.4, 0.25], [T, 0.25], [T + 0.4, 0]])
        return done("踩奶", a, T + 0.5)
    }
    // 站着拨：重心往后坐，压低，近侧前爪横扫出去，跟着探身，收回来看它滚
    @discardableResult func bat(_ q: Ask, _ hook: Bool = false) -> Plan {
        // 缩爪 0.24 秒，两帧内打到，顺势送出去再收回。球就在脚边时先退半步
        if q.ball {
            backOff(q, 272, 412)
        }
        let a = t
        let d = dir
        let g = goal!
        let B = q.at.map { d * ($0 - g.x) - chestX(g) }
        let L = B.map { clamp($0 - 235, 0, 58) } ?? 24
        let X = clamp((B ?? 240.0) - L, 95, 236)
        let h0 = 50.0
        if q.ball {
            wantBall = WantBall(a: a, hits: [[0, hook ? 0.7 : 0.85, hook ? 460 : 640]])
        }
        key(.ex, a, [[0.07, d * 11, out], [1.2, d * 10], [1.4, 0]])
        key(.ey, a, [[0.07, 8, out], [0.6, 7], [1.4, 0]])
        key(.gx, a, [[0.03, 0], [0.2, d * 16], [1.2, d * 16], [1.6, 0]])
        key(.pup, a, [[0.2, 0.9], [1, 0.8], [1.5, 0]])
        key(.x, a, [[0.02, g.x], [0.2, g.x - d * 14], [0.36, g.x + d * L], [0.68, g.x + d * L], [1.25, g.x]])
        key(.hC, a, [[0.24, 226], [0.36, 214], [0.68, 222], [1.35, g.hC]])
        key(.hP, a, [[0.24, 250], [0.55, 256], [1.25, g.hP]])
        key(.headU, a, [[0.24, 82], [0.5, 78], [1.25, 112]])
        key(.headF, a, [[0.24, 92], [0.6, 98], [1.25, 78]])
        frame("n", 0)
        key(.n0, a, [[0.01, 0], [0.17, 1], [0.8, 1], [1.2, 0]])
        if hook {
            key(.nx, a, [[0.01, 70], [0.2, X - 74], [0.25, X - 82], [0.32, X - h0, inn], [0.48, X + 8, out], [0.78, 110], [1.15, 80]])
            key(.ny, a, [[0.01, 70], [0.2, 100], [0.25, 92], [0.32, 58, inn], [0.48, 96, out], [0.78, 128], [1.15, 80]])
            key(.nr, a, [[0.22, 34], [0.32, -10], [0.48, 26], [1, 0]])
            key(.roll, a, [[0.22, -9], [0.4, 16], [0.7, 13], [1.25, 0]])
            key(.arch, a, [[0.22, 10], [0.5, 14], [1.15, 0]])
        } else {
            key(.nx, a, [[0.01, 80], [0.2, X - 116], [0.25, X - 122], [0.32, X - h0, inn], [0.46, X + 6, out], [0.76, 104], [1.15, 80]])
            key(.ny, a, [[0.01, 70], [0.17, 92], [0.25, 88], [0.32, 54, inn], [0.46, 72, out], [0.76, 98], [1.15, 80]])
            key(.nr, a, [[0.22, 34], [0.32, -10], [0.48, 24], [1, 0]])
            key(.roll, a, [[0.24, 5], [0.4, -6], [0.95, 0]])
        }
        ears(a, [[0.18, -0.25], [0.3, 0.15], [0.44, 0.5, out], [0.85, -0.2], [1.35, 0]])
        key(.tail, a, [[0.24, 0.75], [0.42, 1.4, out], [0.9, 1.2], [1.5, 1]])
        key(.lash, a, [[0.14, 0.3], [0.3, 0.3], [0.6, 0]])
        key(.hdy, a, [[0.22, -8], [0.36, -16], [0.62, 6], [1.25, 0]])
        return done(hook ? "侧身一勾" : "拨一下", a, 1.6)
    }
    // 朝它快速拍两下又收回。东西多高就拍多高，高了身子跟着抬一点，低了压一点
    @discardableResult func swat(_ q: Ask) -> Plan {
        unfold(0.3)
        if goal.pose == "stand" {
            backOff(q, 330, 372).planted()
        }
        landed()
        let a = t
        let d = dir
        let g = goal!
        let lo = isLow()
        let H = q.h.map { clamp($0, 20, 420) } ?? 78
        let up = lo ? 0.0 : 44 * clamp((H - 200) / 160) - 44 * clamp((90 - H) / 60)
        let S = g.hC + up - 34
        let X = min(paw0(q, 50, 238, 196), sqrt(max(0, 250 * 250 - sq((H - S)))))
        let Y = max(H + 30 - 26 * clamp((90 - H) / 60), 34)
        ears(a, [[0.09, 0.5, out], [0.3, -0.2], [0.5, 0.6, out], [1.1, 0]])
        key(.ex, a, [[0.05, d * 10, out], [1, d * 10], [1.15, 0]])
        key(.gx, a, [[0.08, 0], [0.3, d * 14], [1, d * 14], [1.4, 0]])
        key(.pup, a, [[0.2, 1], [1, 0.8], [1.4, 0]])
        frame("n", 0)
        key(.n0, a, [[0.04, 0], [0.24, 1], [0.86, 1], [1.25, 0]])
        key(.nx, a, [[0.02, 90], [0.2, X - 84], [0.36, X - 6, inn], [0.46, X, out], [0.6, X - 66], [0.74, X, inn], [0.9, X - 60], [1.2, 90]])
        key(.ny, a, [[0.02, 90], [0.2, Y - 36], [0.36, Y + 16], [0.46, Y - 10, out], [0.6, Y - 22], [0.68, Y + 14], [0.76, Y - 10], [0.9, Y - 34], [1.2, 90]])
        key(.nr, a, [[0.2, 46], [0.36, 26], [0.46, -8], [0.6, 30], [0.68, 24], [0.76, -8], [1.2, 0]])
        key(.hdy, a, [[0.12, 14, out], [0.3, 4], [0.45, -14], [0.62, 0], [0.76, -14], [1.3, 0]])
        key(.hdx, a, [[0.2, -10], [0.45, 10], [0.8, 10], [1.3, 0]])
        if truthy(up) {
            key(.hC, a, [[0.24, g.hC + up, out], [0.86, g.hC + up], [1.3, g.hC]])
        }
        bites = [0.46, 0.74].map { t in (Bite(id: q.id, part: "paw", t: a + t / (mod?.v ?? 1))) }
        return done("拍它", a, 1.4)
    }
    // 用脸颊蹭：贴上去，从嘴角推到耳根，来回两下，尾巴竖直
    @discardableResult func cheek() -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let up = g.pose == "stand"
        ears(a, [[0.4, 0.2], [0.9, 0.6], [2.2, 0.5], [2.8, 0]])
        key(.happy, a, [[0.5, 0], [0.62, 1], [2.3, 1], [2.45, 0]])
        key(.blink, a, [[0.4, 0], [0.65, 1], [2.3, 1], [2.55, 0]])
        key(.hdx, a, [[0.2, -4], [0.6, 34], [1.1, 58], [1.45, 28], [1.95, 56], [2.3, 40], [2.9, 0]])
        key(.hdy, a, [[0.2, 8, out], [0.6, -26], [1.1, 14], [1.45, -24], [1.95, 16], [2.9, 0]])
        key(.roll, a, [[0.25, -4], [0.6, 20], [1.1, -17], [1.45, 17], [1.95, -16], [2.9, 0]])
        key(.gx, a, [[0.6, d * 12], [1.1, -d * 12], [1.45, d * 12], [1.95, -d * 12], [2.8, 0]])
        if up {
            key(.x, a, [[0.1, g.x], [0.6, g.x + d * 14], [1.1, g.x + d * 26], [2.2, g.x + d * 22], [2.95, g.x]])
            key(.headU, a, [[0.6, 76], [2.2, 80], [2.9, 112]])
            key(.tail, a, [[0.5, 1.75, out], [2.3, 1.7], [3, 1]])
            key(.hP, a, [[0.6, g.hP + 12], [2.2, g.hP + 10], [2.9, g.hP]])
            key(.tip, a, [[0.6, 0.7], [2.2, 0.7], [2.7, 0]])
        } else {
            key(.tailF, a, [[0.5, 1], [2.3, 1], [2.9, 0]])
            key(.tip, a, [[0.6, 0.8], [2.2, 0.8], [2.6, 0]])
        }
        return done("用脸蹭", a, 3)
    }
    // 伸爪往里掏：头压低往里看，肩膀一耸一耸
    @discardableResult func dig(_ q: Ask) -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let X = paw0(q, 150, 214, 204)
        var x: [[Double]] = [[0.02, 90], [0.5, X - 30]]
        var y: [[Double]] = [[0.02, 90], [0.45, 150], [0.6, 80]]
        var c: [[Double]] = [[0.5, 214]]
        var r: [[Double]] = [[0.5, 0]]
        for i in stride(from: 0, to: 5, by: 1) {
            let t = 0.62 + Double(i) * 0.42
            x.append([t + 0.14, X]); x.append([t + 0.3, X - 74])
            y.append([t + 0.14, 52]); y.append([t + 0.3, 64]); y.append([t + 0.4, 108])
            c.append([t + 0.14, 204]); c.append([t + 0.32, 220])
            r.append([t + 0.14, -14]); r.append([t + 0.3, 22])
        }
        x.append([3.2, 90])
        y.append([3.1, 90])
        c.append([3.3, g.hC])
        r.append([3.2, 0])
        key(.headU, a, [[0.5, 26], [2.7, 28], [3.3, 112]])
        key(.headF, a, [[0.5, 100], [2.7, 100], [3.3, 78]])
        key(.hC, a, c)
        key(.x, a, [[0.1, g.x], [0.55, g.x + d * 24], [2.7, g.x + d * 24], [3.3, g.x]])
        key(.ey, a, [[0.07, 10, out], [2.7, 10], [2.85, 0]])
        key(.pup, a, [[0.4, 1], [2.6, 1], [3.1, 0]])
        key(.tail, a, [[0.5, 1.4], [2.7, 1.4], [3.3, 1]])
        key(.lash, a, [[0.5, 0], [0.8, 0.35], [2.6, 0.35], [3, 0]])
        frame("n", 0)
        key(.n0, a, [[0.12, 0], [0.45, 1], [2.75, 1], [3.2, 0]])
        key(.nx, a, x)
        key(.ny, a, y)
        key(.nr, a, r)
        ears(a, [[0.4, -0.2], [2.6, -0.1], [3.1, 0]])
        if q.id != nil { bites = (0..<5).map { i in Bite(id: q.id, part: "paw", t: a + (0.76 + Double(i) * 0.42) / (mod?.v ?? 1), ok: true) } } // 五下都挠在它身上
        return done("往里掏", a, 3.4)
    }
    // 坐直，两只前爪都离地，近侧那只举过头顶抓两下
    @discardableResult func reachUp() -> Plan {
        let a = t
        let d = dir
        let g = goal!
        key(.hC, a, [[0.3, 268], [0.62, 330, out], [1.7, 326], [2.3, g.hC]])
        key(.hdy, a, [[0.1, 10, out], [0.3, -6], [0.62, 24], [1.7, 22], [2.4, 0]])
        key(.ey, a, [[0.07, -10, out], [1.7, -10], [1.9, 0]])
        key(.ex, a, [[0.07, d * 6, out], [1.7, d * 6], [1.9, 0]])
        key(.pup, a, [[0.3, 1], [1.7, 0.9], [2.3, 0]])
        key(.roll, a, [[0.6, -10], [1.6, -8], [2.3, 0]])
        frame("n", 0)
        frame("f", 0)
        key(.n0, a, [[0.3, 0], [0.6, 1], [1.65, 1], [2.2, 0]])
        key(.nx, a, [[0.02, 90], [0.6, 120], [0.86, 172], [1.1, 116], [1.38, 176], [1.7, 120], [2.1, 90]])
        key(.ny, a, [[0.02, 110], [0.6, 470, out], [0.8, 556], [0.94, 500, inn], [1.1, 520], [1.32, 556], [1.46, 488, inn], [1.8, 300], [2.1, 90]])
        key(.nr, a, [[0.6, 86], [0.8, 92], [0.96, 40], [1.12, 84], [1.32, 90], [1.48, 36], [2.1, 0]])
        key(.pad, a, [[0.4, 0], [0.6, 1], [1.5, 1], [1.7, 0]])
        key(.f0, a, [[0.32, 0], [0.62, 1], [1.6, 1], [2.15, 0]])
        key(.fx, a, [[0.02, 90], [0.62, 128], [1.6, 124], [2.1, 90]])
        key(.fy, a, [[0.02, 110], [0.62, 296], [1.6, 286], [2.1, 90]])
        key(.fr, a, [[0.62, 46], [1.6, 40], [2.1, 0]])
        ears(a, [[0.3, -0.3], [1.6, -0.2], [2.2, 0]])
        key(.tailF, a, [[0.4, 1], [1.8, 1], [2.5, 0]])
        key(.lash, a, [[0.5, 0.6], [1.6, 0.5], [2, 0]])
        return done("立起来够", a, 2.6)
    }
    // 伏下来盯着
    @discardableResult func crouch(_ q: Ask) -> Plan {
        facing(q)
        let a = t, d = dir, g = goal!
        key(.hC, a, [[0.6, 160]]).key(.hP, a, [[0.6, 210]]).key(.headU, a, [[0.6, 64]]).key(.headF, a, [[0.6, 100]]).key(.tail, a, [[0.6, 0.3]]).key(.x, a, [[0.6, g.x - d * 16]]).key(.pup, a, [[0.5, 1]])
        return lurk("伏下来", a, 1.1, q)
    }
    // 压低身子盯住：胸贴近地面，屁股高，尾巴贴地慢扫，一点点往后沉
    @discardableResult func stalk(_ q: Ask) -> Plan {
        facing(q)
        let a = t
        let d = dir
        let g = goal!
        key(.hC, a, [[0.6, 170], [3, 166]])
        key(.hP, a, [[0.6, 224], [3, 218]])
        key(.headU, a, [[0.6, 66], [3, 62]])
        key(.headF, a, [[0.6, 100], [3, 104]])
        key(.tail, a, [[0.6, 0.3]])
        key(.lash, a, [[0.6, 0.2], [1.2, 0.45], [3, 0.5]])
        key(.pup, a, [[0.5, 1]])
        key(.x, a, [[0.6, g.x - d * 14], [3, g.x - d * 24]])
        ears(a, [[0.09, 0.5, out], [0.4, -0.3]])
        if q.at == nil && mind == nil { key(.ex, a, [[0.07, d * 11, out], [3, d * 10]]).key(.gx, a, [[0.1, 0], [0.4, d * 14]]) }
        return lurk("压低盯住", a, 3, q)
    }
    // 翻个身，肚皮一闪
    @discardableResult func rollOver() -> Plan {
        let a = t
        ears(a, [[0.2, 0.3], [0.7, 0.55], [2.2, 0.4], [3, 0]])
        key(.hdy, a, [[0.2, 12], [0.45, 4], [0.8, 0]])
        key(.flop, a, [[0.2, 0], [1.3, 1.05], [1.55, 1], [2.45, 1], [3.6, 0]])
        key(.tailF, a, [[0.25, 0], [0.8, 1], [3.6, 1], [4.2, 0]])
        key(.roll, a, [[1.4, 0], [1.8, 14], [2.3, -10], [2.8, 0]])
        key(.kick, a, [[1.45, 0], [1.75, 0.5], [2.05, -0.1], [2.4, 0.4], [2.75, 0]])
        key(.hug, a, [[1.5, 0], [1.9, 0.5], [2.4, 0]])
        key(.happy, a, [[1.3, 0], [1.42, 1], [2.5, 1], [2.65, 0]])
        key(.blink, a, [[1.25, 0], [1.45, 1], [2.45, 1], [2.7, 0]])
        return done("翻个身", a, 4.2)
    }
    // 坐着舔爪子：爪子停在嘴边，舌头反复，不碰脸
    @discardableResult func lickPaw() -> Plan {
        let a = t
        var x: [[Double]] = [[0.02, -20], [0.5, -26]]
        var y: [[Double]] = [[0.02, -170], [0.5, -112]]
        var tg: [[Double]] = []
        var h: [[Double]] = [[0.5, -30]]
        var t = 0.55
        for i in stride(from: 0, to: 9, by: 1) {
            let pause = i == 4 ? 0.5 : 0.0
            tg.append([t + 0.06, 0]); tg.append([t + 0.15, 1]); tg.append([t + 0.27, 1]); tg.append([t + 0.36, 0])
            x.append([t + 0.12, -30]); x.append([t + 0.34, -22])
            y.append([t + 0.12, -122]); y.append([t + 0.34, -96])
            h.append([t + 0.12, -28]); h.append([t + 0.34, -44])
            t += 0.38 + pause
        }
        x.append([t + 0.4, -20])
        y.append([t + 0.4, -180])
        h.append([t + 0.5, 0])
        frame("n", 1)
        key(.nx, a, x)
        key(.ny, a, y)
        key(.nr, a, [[0.5, 96], [t, 84], [t + 0.4, 0]])
        key(.n0, a, [[0.08, 0], [0.42, 1], [t + 0.02, 1], [t + 0.45, 0]])
        key(.hdy, a, h)
        key(.tongue, a, tg)
        key(.roll, a, [[0.5, 9], [t * 0.5, 13], [t, 7], [t + 0.5, 0]])
        key(.blink, a, [[0.3, 0], [0.5, 1], [2.1, 1], [2.25, 0.2], [2.45, 0.2], [2.6, 1], [t, 1], [t + 0.25, 0]])
        return done("舔爪子", a, t + 0.7)
    }
    // 眯起眼，被摸的地方往手上顶
    // 低头用额头顶上去，再侧过脸顺势蹭过去，回头又蹭一下。顶东西是往前凑；顶你是朝屏幕凑过来，脸大一圈
    @discardableResult func headButt(_ q: Ask) -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let you = q.at == nil
        let far = you ? 0.0 : clamp(d * (q.at! - headAt(pose(a))[0]) - 184 - or(q.r, 0), -20, 130)
        let L = far * 0.5
        let h = far * 0.5
        let s = you ? 1.25 : 0.0
        if you {
            see(a, 2.2)
        }
        key(.loom, a, [[0.3, 0.35 * s], [0.62, s, out], [0.8, 0.72 * s], [1.3, 0.95 * s], [1.8, 0.85 * s], [2.6, 0]])
        key(.x, a, [[0.12, g.x - d * 8], [0.62, g.x + d * L, out], [1.9, g.x + d * (L + 10)], [2.6, g.x]])
        key(.hdx, a, [[0.2, -8], [0.62, h, out], [0.76, h - 9], [1.3, h + 30], [1.8, h + 8], [2.6, 0]])
        key(.hdy, a, [[0.12, 6, out], [0.45, -44], [0.62, -34, out], [0.76, -38], [1.3, 14], [1.8, -6], [2.6, 0]])
        key(.nod, a, [[0.45, 1], [0.8, 0.9], [1.3, -0.4], [1.8, 0.3], [2.6, 0]])
        key(.roll, a, [[0.45, 4], [0.76, 8], [1.3, -20], [1.8, 13], [2.6, 0]])
        key(.headU, a, [[0.5, 84], [1.9, 92], [2.6, g.headU]])
        key(.blink, a, [[0.45, 0], [0.62, 1], [1.95, 1], [2.25, 0]])
        key(.happy, a, [[0.6, 0], [0.7, 1], [1.95, 1], [2.05, 0]])
        ears(a, [[0.35, 0.1], [0.62, 0.6, out], [1.9, 0.45], [2.5, 0]])
        key(.tail, a, [[0.4, 1.8, out], [2.1, 1.75], [2.8, 1]])
        key(.tip, a, [[0.4, 0], [0.8, 0.9], [2, 0.9], [2.5, 0]])
        key(.hP, a, [[0.62, g.hP + 10], [2, g.hP + 10], [2.6, g.hP]])
        return done("额头顶一下，蹭过去", a, 2.6)
    }
    @discardableResult func leanIn(_ q: Ask) -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let s = (or(q.side, d)) * d
        ears(a, [[0.12, 0.55, out], [2.2, 0.4], [2.8, 0]])
        key(.happy, a, [[0.14, 1, out], [2.3, 1], [2.42, 0]])
        key(.blink, a, [[0.14, 1, out], [2.3, 1], [2.55, 0]])
        key(.hdx, a, [[0.12, 6 * s, out], [0.5, 34 * s], [1.1, 26 * s], [1.7, 36 * s], [2.8, 0]])
        key(.hdy, a, [[0.12, -10, out], [0.5, 22], [1.1, 12], [1.7, 24], [2.8, 0]])
        key(.roll, a, [[0.12, 0], [0.5, -17 * s], [1.1, -11 * s], [1.7, -18 * s], [2.8, 0]])
        if g.pose == "stand" {
            key(.x, a, [[0.1, g.x], [0.55, g.x + d * s * 22], [2, g.x + d * s * 22], [2.8, g.x]])
            key(.tail, a, [[0.45, 1.7, out], [2.2, 1.6], [3, 1]])
            key(.tip, a, [[0.5, 0.8], [2.2, 0.8], [2.7, 0]])
        } else {
            key(.tailF, a, [[0.45, 1], [2.3, 1], [2.9, 0]])
            key(.tip, a, [[0.6, 0.9], [2.2, 0.9], [2.7, 0]])
        }
        return done("往手上靠", a, 3)
    }
    // 绷紧：一下踮起脚，全身往里往上提，四脚并到肚子底下，尾巴笔直，看着你绷住。从头到尾只往一个方向变：背越拱越高，身子往正面拧、越收越窄，脚越并越拢，单看一眼就知道到哪了。
    // 一下全松：塌下来、闭眼呼一口气，再慢慢站好。hold 从开始到松开几秒，不管动作快慢都按它来；不给就是短短一下
    @discardableResult func clench(_ q: Ask) -> Plan {
        let a = t, d = dir, g = goal!, n = clamp(or(q.hold, 1), 0.6, 10), T = n * or(q.v, 1), E = T + 0.22, Z = T + 1.3
        func up(_ n: Ch, _ v: Double, _ top: Double, _ slack: Double) { // 一下到 v，绷着慢慢到 top。头不许往下走，低了就像在往下使劲；松开先塌过头，再回到站着
            key(n, a, [[0.17, v, out], [max(0.3, T - 0.1), top, lin], [T, top], [E, slack, out], [T + 0.55, slack], [Z, or(g[n], 0)]]) }
        up(.toe, 0.55, 1.5, 0); up(.hC, 288, 300, 226); up(.hP, 292, 300, 236); up(.cmp, 35, 78, -6)
        up(.headU, 84, 100, 78); up(.headF, 110, 110, 96); up(.tail, 2.87, 2.87, 0.35)
        func arch(_ s: Double) -> Double { lerp(150, 550, clamp(s / T)) }
        var r: [[Double]] = [[0.17, arch(0), out]], s = 0.17, i = 0 // 使着劲：背上一紧一紧，快到头时最明显
        while s + 0.3 < T { s += [0.16, 0.12, 0.18, 0.13][i % 4]; r.append([s, arch(s) + (i % 2 == 0 ? 1 : -1) * (1 + 6 * s * s / (T * T))]); i += 1 }
        key(.arch, a, r + [[T, arch(T)], [E, -16, out], [T + 0.55, -16], [Z, 0]])
        func strain(_ n: Ch, _ v0: Double, _ v1: Double) { key(n, a, [[0.2, v0, out], [0.3 * T + 0.2, v0], [T, v1], [T + 0.15, 0, out]]) }
        strain(.tip, 0.1, 0.35); strain(.squint, 0.3, 0.5); strain(.sad, 0.1, 0.2); strain(.pup, 0.5, 0.5) // 使着劲，可是嘴角是上扬的，不凶
        strain(.whisk, 0.5, 0.9)
        ears(a, [[0.12, -0.3, out], [T, -0.3], [E, 0.3, out], [T + 0.6, 0.25], [Z, 0]])
        key(.blink, a, [[T, 0], [E, 1, out], [T + 0.6, 1], [T + 0.95, 0]])
        key(.yawn, a, [[T + 0.06, 0], [T + 0.24, 0.13, out], [T + 0.5, 0.1], [T + 0.7, 0]]).key(.smile, a, [[0.2, 1, out], [T + 0.8, 1], [Z, 0]])
        see(a, n)
        let y0 = at(.yawC, a), turn = d < 0 ? -1.0 : 1.0, w0 = 0.2, w1 = 0.8, c0 = P2(at(.x, a), at(.z, a)) // 身子往正面拧，越收越窄：开头拧多少、最后拧多少。再多拱背就被头挡住了
        for c in [Ch.yawC, .yawP, .yawH] { let o = at(c, a); key(c, a, [[0.17, o + turn * w0, out], [max(0.3, T - 0.1), o + turn * w1, lin], [T, o + turn * w1], [E, o, out]]) }
        let pairs: [Foot] = d < 0 ? [.LH, .RF, .RH, .LF] : [.RH, .LF, .LH, .RF] // 对角的两只一起，先近后远
        for (j, f) in pairs.enumerated() {
            let w = Double(j / 2) * 0.1, home = g.feet[f]!, o = home - c0, al = (o * fwd(y0)).sum(), sd = (o * left(y0)).sum()
            func at(_ u: Double) -> P2 { let y = y0 + turn * lerp(w0, w1, u), k = lerp(0.6, 0.3, u); return c0 + fwd(y) * (al * k) + left(y) * (sd * lerp(0.85, 0.75, u)) }
            step(f, a + 0.01 + w, a + 0.1 + w, at(0), 16)
            if n > 2 { for k in [1.0, 2] { let b = a + T * k / 3 + Double(j) * 0.13; step(f, b, b + 0.12, at(k / 2), 12) } } // 绷得久的，中间往里挪两回小步
            step(f, a + T + w, a + T + 0.1 + w, home, 12) }
        return done("绷紧", a, Z)
    }
    // 休息时陪着你：趴着，抬着头、耳朵朝前，一直睁眼看着你，隔一阵轻轻点一下头，尾巴尖慢慢动。眼睛只快快地眨，不眯也不慢慢闭：闭眼是练完了
    @discardableResult func restWith(_ q: Ask) -> Plan {
        let a = t, T = clamp(or(q.hold, 6), 2, 10)
        func stay(_ n: Ch, _ v: Double) { key(n, a, [[0.5, v], [T - 0.4, v], [T, 0]]) }
        see(a, T - 0.1)
        ears(a, [[0.3, -0.3], [T - 0.4, -0.3], [T, 0]])
        stay(.smile, 0.9); stay(.pup, 0.5); stay(.roll, -5); stay(.tip, 0.5)
        var y: [[Double]] = [[0.5, 14]], b: [[Double]] = [], s = 0.8 // 点头，点完眨一下
        while s + 1.1 < T { y += [[s, 14], [s + 0.22, -4], [s + 0.5, 16], [s + 0.7, 14]]; if s + 1.6 < T { b += [[s + 1, 0], [s + 1.07, 1], [s + 1.1, 1], [s + 1.2, 0]] }; s += 2.6 }
        key(.hdy, a, y + [[T - 0.4, 14], [T, 0]]).key(.blink, a, [[0.15, 0]] + b + [[T, 0]])
        return done("趴着陪你", a, T)
    }
    // 做得好：朝你慢慢眨一下眼，然后侧着躺下去，闭上眼
    @discardableResult func wellDone() -> Plan {
        see(t, 1.3); lids(t + 0.02, 1); key(.smile, t, [[0.3, 0.8], [3, 0.8], [3.6, 0]])
        t += 1.3
        go("side")
        if tr.blink.end < 1 { tr.blink.to(t - 0.45, t, 1) }
        return self
    }
    // 拱背侧身：四条腿绷直、收拢，背拱起来，毛全炸开，侧着身子僵僵地小步挪
    @discardableResult func archBack(_ q: Ask) -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let T = 1.6 + clamp(or(q.hold, 1.6), 0.6, 8)
        let N = d < 0 ? "L" : "R"
        let F = d < 0 ? "R" : "L"
        let f0 = g.feet
        func z(_ f: Foot, _ k: Double, _ t: Double) {
            step(f, a + t, a + t + 0.2, f0[f]! + P2(d * k, 0), 20)
        }
        ears(a, [[0.09, 1.1, out], [T, 1], [T + 0.6, 0]])
        key(.puff, a, [[0.05, 0], [0.24, 1, out], [T, 0.85], [T + 1.1, 0]])
        key(.arch, a, [[0.08, 0], [0.34, 118, out], [T, 108], [T + 0.7, 0]])
        key(.cmp, a, [[0.1, 0], [0.4, 40, out], [T, 38], [T + 0.7, 0]])
        key(.hC, a, [[0.36, 240, out], [T, 238], [T + 0.6, g.hC]])
        key(.hP, a, [[0.36, 272, out], [T, 268], [T + 0.6, g.hP]])
        key(.headU, a, [[0.32, 26, out], [T, 32], [T + 0.6, 112]])
        key(.headF, a, [[0.32, 104, out], [T, 106], [T + 0.6, 78]])
        key(.tail, a, [[0.3, 1.5, out], [T, 1.45], [T + 0.8, 1]])
        key(.tip, a, [[0.4, 0.5], [T, 0.6], [T + 0.5, 0]])
        key(.mad, a, [[0.1, 0.5, out], [T, 0.4], [T + 0.4, 0]])
        key(.pup, a, [[0.14, 1, out], [T, 0.9], [T + 0.7, 0]])
        z(Foot(N + "H"), 30, 0.1)
        z(Foot(F + "H"), 30, 0.18)
        z(Foot(N + "F"), -20, 0.32)
        z(Foot(F + "F"), -20, 0.42)
        let n = floor((T - 1.1) / 0.9)
        var r: [[Double]] = [[0.7, 0]]
        for i in stride(from: 0, to: Int(n), by: 1) {
            let t = 0.85 + Double(i) * 0.9
            for (j, m) in [(Foot(F + "H"), 14.0, 30.0), (Foot(N + "F"), 10.0, -20.0), (Foot(N + "H"), 14.0, 30.0), (Foot(F + "F"), 10.0, -20.0)].enumerated() {
                z(m.0, m.2 + (i % 2 != 0 ? 0 : -m.1), t + Double(j) * 0.16)
            }
            r.append([t + 0.3, i % 2 != 0 ? 0 : -9])
        }
        r.append([T + 0.4, 0])
        key(.x, a, r.map { [$0[0], g.x + d * $0[1]] })
        for (i, s) in ["N", "F"].enumerated() {
            let S = s == "N" ? N : F
            z(Foot(S + "H"), 0, T + 0.1 + Double(i) * 0.18)
            z(Foot(S + "F"), 0, T + 0.3 + Double(i) * 0.18)
        }
        return done("拱背炸毛", a, T + 1.1)
    }
    // 缩成一团：趴得更低，头缩进肩里，尾巴贴身，耳朵压向两边，几乎不动，只有眼睛扫来扫去
    @discardableResult func huddle(_ q: Ask) -> Plan {
        let a = t
        let d = dir
        let T = clamp(or(q.hold, 3.4), 1.5, 12)
        let S = lerp(1.1, 0.25, sq((or(q.hurry, 0))))
        var x: [[Double]] = [[0.4, 0]]
        // 平常慢慢伏下去，吓着了才一下子缩起来
        do {
            var t = 0.8, i = 0
            while t < T - 0.3 {
                defer { t += 0.9; i += 1 }
                x.append([t, (i % 2 != 0 ? -1 : 1) * d * 10]); x.append([t + 0.7, (i % 2 != 0 ? -1 : 1) * d * 9])
            }
        }
        x.append([T + 0.2, 0])
        ears(a, [[0.12, 0.9, out], [T, 0.8], [T + 0.7, 0]])
        key(.hdy, a, [[S, -40], [T, -38], [T + 0.8, 0]])
        key(.hdx, a, [[S, -30], [T, -28], [T + 0.8, 0]])
        key(.low, a, [[S, 40], [T, 36], [T + 0.8, 0]])
        key(.va, a, [[S, -0.5], [T, -0.5], [T + 0.8, 0]])
        key(.pup, a, [[0.14, 1, out], [T, 0.9], [T + 0.7, 0]])
        key(.ex, a, x)
        key(.tailF, a, [[0.3, 0]])
        bl(a, T * 0.6)
        return done("缩成一团", a, T + 0.9)
    }
    // 被摸烦了：背上皮肤抽两下，尾尖甩，扭头看着那只手。身子不挪
    @discardableResult func itch(_ q: Ask) -> Plan {
        let a = t
        let d = dir
        let s = or(q.side, -d)
        for t in [0.0, 0.62] {
            key(.rip, a + t, [[0.02, 0.02], [0.42, 0.98, lin], [0.44, 0]])
        }
        ears(a, [[0.2, 0.3], [0.5, 0.85, out], [1.9, 0.6], [2.4, 0]])
        key(.ex, a, [[0.3, 0], [0.38, s * 11, out], [1.8, s * 11], [1.95, 0]])
        key(.ey, a, [[0.3, 0], [0.38, 4], [1.8, 4], [2, 0]])
        key(.hy, a, [[0.4, 0], [0.68, s * 0.56], [1.75, s * 0.56], [2.2, 0]])
        key(.gx, a, [[0.4, 0], [0.68, s * 18], [1.75, s * 18], [2.2, 0]])
        key(.hdy, a, [[0.12, -6, out], [0.68, -16], [1.75, -14], [2.2, 0]])
        key(.roll, a, [[0.4, 0], [0.7, 7 * s * -d], [1.7, 6 * s * -d], [2.2, 0]])
        key(.squint, a, [[0.5, 0.3], [1.7, 0.3], [2.1, 0]])
        if goal.pose != "stand" {
            key(.tailF, a, [[0.3, 1, out], [2, 1], [2.6, 0]])
        }
        key(.lash, a, [[0.15, 0.5, out], [1.7, 0.45], [2.2, 0]])
        return done("皮肤抽一下，看着手", a, 2.6)
    }
    // 背一沉，身子往另一边让，耳朵向后，回头看手
    @discardableResult func twistAway(_ q: Ask) -> Plan {
        let a = t
        let d = dir
        let g = goal!
        let s = (or(q.side, d)) * d
        ears(a, [[0.09, 1.1, out], [0.8, 0.8], [1.4, 0]])
        key(.hdx, a, [[0.19, -36 * s, out], [0.7, -32 * s], [1.4, 0]])
        key(.hdy, a, [[0.18, -30, out], [0.7, -18], [1.4, 0]])
        key(.roll, a, [[0.14, 15 * s, out], [0.7, 12 * s], [1.4, 0]])
        key(.ex, a, [[0.25, 0], [0.33, d * s * 11], [1, d * s * 11], [1.15, 0]])
        key(.squint, a, [[0.1, 0.5, out], [0.8, 0.35], [1.3, 0]])
        key(.blink, a, [[0.07, 1, out], [0.2, 1], [0.32, 0]])
        if g.pose == "stand" {
            key(.hC, a, [[0.2, g.hC - 40, out], [0.6, g.hC - 26], [1.35, g.hC]])
            key(.hP, a, [[0.12, g.hP - 24, out], [0.6, g.hP - 14], [1.35, g.hP]])
            key(.x, a, [[0.14, g.x - d * s * 22, out], [0.8, g.x - d * s * 20], [1.4, g.x]])
            key(.arch, a, [[0.12, -26, out], [0.7, -14], [1.35, 0]])
            key(.tail, a, [[0.2, 0.7], [0.9, 0.7], [1.5, 1]])
        } else {
            key(.tailF, a, [[0.2, 1, out], [0.9, 1], [1.5, 0]])
        }
        key(.lash, a, [[0.2, 0.7, out], [0.8, 0.6], [1.2, 0]])
        return done("躲开", a, 1.5)
    }
}
