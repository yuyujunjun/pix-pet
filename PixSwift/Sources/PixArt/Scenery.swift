import CoreGraphics
import Foundation
import PixCore

/// 房间本身：窗外、墙、地、摆设，还有窝、箱子、球。猫不打交道的摆设，位置就写在这里
enum Scenery {
    static let window = (x: 1260.0, half: 400.0, top: -900.0, sill: 318.0), width = 6300.0, floor = World.screen(World.wall)
    static let rug = (x: 2850.0, y: 818.0, rx: 690.0, ry: 196.0), lamp = 4640.0, shelf = (x: 420.0, y: -330.0), picture = (x: 2760.0, y: -360.0)

    static func hash(_ k: Int) -> Double {
        let n = UInt32(truncatingIfNeeded: k); var t = (n ^ n >> 15) &* (1 | n) &+ 0x6D2B79F5; t = (t &+ (t ^ t >> 7) &* (61 | t)) ^ t; return Double(t ^ t >> 14) / 4294967296
    }
    /// 窗外。先画，再由带窗洞的墙盖住四周
    static func outside(_ L: Light) -> Art {
        let w = window, x = w.x - w.half - 30, X = 2 * w.half + 60, y = w.top - 30, b = w.sill
        return R(x, y, X, b - y + 20, L.low) + P("M\(x) \(y)H\(x + X)V\(b - 640)Q\(w.x + 120) \(b - 560) \(x) \(b - 680)Z", mix(L.top, L.low, 0.5)) + P("M\(x) \(y)H\(x + X)V\(b - 930)Q\(w.x - 90) \(b - 840) \(x) \(b - 900)Z", L.top)
            + P("M\(x) \(b - 175)Q\(x + 210) \(b - 290) \(x + 430) \(b - 190)T\(x + X) \(b - 235)V\(b + 20)H\(x)Z", L.far)
            + P("M\(x) \(b - 80)Q\(x + 90) \(b - 150) \(x + 190) \(b - 92)Q\(x + 300) \(b - 60) \(x + 450) \(b - 96)Q\(x + 560) \(b - 180) \(x + 680) \(b - 100)Q\(x + 760) \(b - 80) \(x + X) \(b - 120)V\(b + 20)H\(x)Z", L.near)
    }
    static func cloud(_ x: Double, _ y: Double, _ k: Double) -> String { "M\(x - 130 * k) \(y)q\(8 * k) \(-48 * k) \(62 * k) \(-42 * k)q\(24 * k) \(-58 * k) \(84 * k) \(-30 * k)q\(70 * k) \(-18 * k) \(76 * k) \(38 * k)q\(44 * k) \(2 * k) \(38 * k) \(34 * k)Z" }
    /// 会动的天：星、月、云、偶尔一群鸟。每样各是一片，动的是位置和明暗，画不用重画
    static func alive(_ L: Light, _ t: Double, _ hour: Double) -> [Piece] {
        let x0 = window.x - window.half, X = 2 * window.half, b = window.sill, T = window.top, now = "\(L.h)"; var s: [Piece] = []
        func add(_ id: String, _ key: String?, _ x: Double, _ y: Double, _ alpha: Double = 1, _ art: @escaping () -> Art) { s.append(Piece(id: id, key: key, z: -1e4, h: 0, at: CGPoint(x: x, y: y), alpha: alpha, art: art)) }
        if L.star > 0.02 { for i in 0..<13 { let r = 3 + 2.5 * hash(i + 90), tw = sin(t * (0.5 + hash(i) * 0.7) + Double(i) * 2); add("star\(i)", "", x0 + 30 + hash(i * 31 + 5) * (X - 60), T + 40 + hash(i * 17 + 9) * 620, L.star * (0.5 + 0.3 * tw)) { E(0, 0, r, r, hex("#fdf3d3")) } } }
        let mu = mod(hour - 18.4, 24) / 12.4
        if mu < 1 { let c = hex("#f8efd2"); add("moon", "", x0 - 90 + mu * (X + 180), b - 880 - 190 * sin(.pi * mu)) { E(0, 0, 66, 66, c, alpha: 0.14) + P("M14 -40a42 42 0 1 0 28 54a34 34 0 0 1 -28 -54Z", c) } } // 从窗左边进，天亮前从右边出
        let white = mix(L.low, RGB(255, 252, 244), 0.62 * (1 - L.star) + 0.06)
        for (i, (y, k)) in [(440.0, 1.0), (700, 0.72), (250, 1.15)].enumerated() { let n = Double(i), go = n * 610 + 90 + t * (3.2 + n * 0.9); add("cloud\(i)", now, x0 - 260 + mod(go, X + 520), T + y, L.star > 0.5 ? 0.35 : 0.85) { P(cloud(0, 0, k), white) } }
        let g = Int((t / 47).rounded(.down)), u = mod(t, 47) / 13 // 每 47 秒一小群鸟经过，约一半的轮次没有
        if L.star < 0.32, u < 1, hash(g * 13 + 3) < 0.55 {
            let right = hash(g + 7) < 0.5, run = u * (X + 220), gray = mix(L.near, RGB(70, 62, 70), 0.6)
            for i in 0...Int(hash(g + 40) * 3) { let n = Double(i), a = 13 * sin(t * 8.5 + n * 1.3); add("bird\(i)", nil, right ? x0 - 60 + run - n * 62 : x0 + X + 60 - run + n * 62, b - 470 - 150 * hash(g) + 26 * sin(u * 5 + n) + Double(i % 2) * 34) { P("M-24 \(-a)Q-10 -9 0 0Q10 -9 24 \(-a)", nil, 6, gray) } }
        }
        return s
    }
    /// 练习室：素墙、一轮浅色的圆、一块圆垫子，别的什么都没有
    static func gym(_ L: Light) -> Art {
        func c(_ s: String) -> RGB { L.c(s) }
        let F = floor, a = -400.0, W = width + 800, x = 3000.0, y = rug.y - 125
        return R(a, -2600, W, F + 2600, c("#dbe4d8")) + E(x, F - 760, 560, 560, c("#e9eee2")) + R(a, F, W, 2400, c("#cdbfa6")) + R(a, F - 30, W, 30, c("#eef2e8")) + P("M\(a) \(F)H\(a + W)M\(a) \(F - 30)H\(a + W)", nil, 4, c("#b9c4b4"))
            + E(x, y + 8, 640, 170, c("#a99c84")) + E(x, y, 640, 166, c("#7fa08c")) + E(x, y, 560, 138, nil, 7, c("#a3bfae")) }
    /// 一口带盖的锅，底在 0
    static func pot(_ c: (String) -> RGB) -> Art { let d = c("#95563f")
        return P("M-130 -134H130V-34Q130 0 90 0H-90Q-130 0 -130 -34Z", c("#cf7f63"), 6, d) + P("M-130 -96h-44M130 -96h44", nil, 18, d) + P("M-142 -134Q0 -200 142 -134Z", c("#dd967b"), 6, d) + E(0, -180, 18, 15, d) }
    /// 按钮上的小图，和玩具架上的同一种画法
    static let badges: [String: Art] = [
        "kitchen": pot { hex($0) },
        "home": P("M-74 -6L-66 -74L-34 -46H34L66 -74L74 -6Z", hex("#d98a76"), line) + R(-56, -8, 112, 74, hex("#fff3df"), 8, line) + P("M-20 66V28Q-20 8 0 8Q20 8 20 28V66Z", hex("#b9c7b2"), line), // 屋顶是两只耳朵
        "gym": R(-56, -8, 112, 16, hex("#d9a877"), 4, line) + R(-88, -24, 20, 48, hex("#9fc0ad"), 7, line) + R(88 - 20, -24, 20, 48, hex("#9fc0ad"), 7, line) + R(-66, -44, 26, 88, hex("#7fa08c"), 9, line) + R(40, -44, 26, 88, hex("#7fa08c"), 9, line),
        "bell": E(0, -56, 15, 15, nil, 9, hex("#b98a3a")) + E(0, 0, 52, 52, hex("#f0c65a"), line) + P("M-51 -4Q0 16 51 -4", nil, 7, hex("#b98a3a")) + P("M0 20V48", nil, line) + E(0, 20, 10, 10, ink) + E(-20, -24, 11, 8, hex("#fff4cf"))]
    /// 厨房：瓷砖墙、一排柜子、灶上炖着锅、案板上搁着菜。菜谱盖住上半面墙，所以东西都摆在台面上下
    static func kitchen(_ L: Light) -> Art {
        func c(_ s: String) -> RGB { L.c(s) }
        let F = floor, a = -400.0, W = width + 800, T = F - 470, edge = c("#a98f78"), x = 3000.0
        var s = R(a, -2600, W, F + 2600, c("#efe6d6")), p = ""
        for i in 0..<12 { let y = T - 40 - Double(i) * 130; p += "M\(a) \(y)H\(a + W)"; for j in 0..<24 { p += "M\(x - 1500 + Double(j) * 130 + Double(i % 2) * 65) \(y)v-130" } }; s += P(p, nil, 4, c("#e0d3bd"))
        s += R(a, F, W, 2400, c("#d2bda2")) + P("M\(a) \(F + 170)H\(a + W)M\(a) \(F + 400)H\(a + W)M\(a) \(F + 700)H\(a + W)", nil, 4, c("#c5ae92"))
        s += R(a, T, W, F - T - 36, c("#b9c7b2")) + R(a, F - 36, W, 36, c("#8f9c8a")) // 柜子和踢脚
        for j in 0..<8 { let u = x - 1480 + Double(j) * 370; s += R(u + 14, T + 40, 342, F - T - 100, c("#c6d2bf"), 14, 5, c("#98a892")) + P("M\(u + 150) \(T + 84)h70", nil, 14, c("#a58771")) }
        s += R(a, T - 40, W, 50, c("#f6eee0"), 0, 5, edge) // 台面
        let g = x + 330, y = T - 40; s += R(g - 190, y - 16, 380, 18, c("#6f6a6c"), 8) // 灶和锅
        s += pot(c).moved(g, y - 16)
        let b = x - 330; s += R(b - 200, y - 22, 400, 24, c("#c99f74"), 9, 5, c("#9c7650")) // 案板：番茄、青椒、一把小葱
        for (d, r) in [(-120.0, 42.0), (-40, 38)] { s += E(b + d, y - 20 - r, r + 4, r, c("#d9644f"), 5, c("#a5402f")) + P("M\(b + d - 16) \(y - 20 - 2 * r)l16 9l16 -9", nil, 7, c("#6f9160")) }
        s += P("M\(b + 30) \(y - 32)Q\(b + 110) \(y - 46) \(b + 176) \(y - 96)M\(b + 30) \(y - 32)Q\(b + 120) \(y - 34) \(b + 196) \(y - 62)", nil, 13, c("#7fa566")) + P("M\(b + 14) \(y - 32)h34", nil, 17, c("#f4f1e2"))
        return s + E(x, rug.y - 100, 560, 130, c("#c9a98f")) + E(x, rug.y - 104, 540, 120, c("#dfc4ac")) }
    static func room(_ L: Light) -> Art {
        func c(_ s: String) -> RGB { L.c(s) }
        let w = window, x = w.x - w.half, X = w.x + w.half, T = w.top, B = w.sill, F = floor, a = -400.0, Z = width + 400, edge = c("#b79e86"), soft = c("#d3bfa8")
        var s = P("M\(a) -2600H\(Z)V\(F)H\(a)ZM\(x) \(T)V\(B)H\(X)V\(T)Z", c("#f3e8d9"), evenOdd: true)
        s += R(a, F, Z - a, 2400, c("#dfc9ae")) + R(a, F - 44, Z - a, 44, c("#faf2e6")) + P("M\(a) \(F)H\(Z)M\(a) \(F - 44)H\(Z)", nil, 4, soft)
        var p = ""; for i in 0..<8 { let y = F + 150 + Double(i) * 190; p += "M\(a) \(y)H\(Z)"; for j in 0..<3 { p += "M\(j * 1500 + (i * 611) % 1500) \(y)v190" } }; s += P(p, nil, 4, c("#d7c0a5"))
        // 地毯：给走道一个落点，也把手机下半屏托住
        let g = rug; s += E(g.x, g.y, g.rx, g.ry, c("#cfb8a4")) + E(g.x, g.y - 6, g.rx - 8, g.ry - 6, c("#ead8c6")) + E(g.x, g.y - 6, g.rx - 62, g.ry - 30, nil, 9, c("#d3b7a3"))
        if L.sun > 0.02 { // 窗光落在地上，随钟点从右边移到左边
            let d = lerp(420, -200, clamp((L.h - 6) / 13)), y0 = F + 30, y1 = F + 300; var q = ""
            for (m, n) in [(x + 40, w.x - 16), (w.x + 16, X - 40)] { q += poly((m + d * 0.4, y0), (n + d * 0.4, y0), (n + d, y1), (m + d, y1)) }
            s += P(q, mix(RGB(255, 246, 222), RGB(255, 206, 150), clamp((L.h - 15.5) / 3)), alpha: 0.42 * L.sun)
        }
        // 窗框、窗台、窗帘
        let fr = c("#fbf4e9"), mid = lerp(T, B, 0.36), frame = "M\(x) \(T)H\(X)V\(B)H\(x)Z"
        s += P(frame, nil, 40, edge) + P(frame, nil, 27, fr) + P("M\(w.x) \(T + 14)V\(B - 14)M\(x + 14) \(mid)H\(X - 14)", nil, 26, edge) + P("M\(w.x) \(T + 8)V\(B - 8)M\(x + 8) \(mid)H\(X - 8)", nil, 14, fr)
        s += P(poly((x + 14, mid + 14), (x + 74, mid + 44), (x + 74, B + 4), (x + 14, B - 14)), c("#f1e4d2"), 5, edge) + P(poly((x + 27, mid + 44), (x + 61, mid + 62), (x + 61, B - 30), (x + 27, B - 40)), mix(L.low, L.top, 0.3), 4, edge) // 左下这扇向屋里开着
        s += R(x - 70, B, X - x + 140, 36, fr, 12, line, edge)
        let cu = c("#ecdac5"), cl = c("#d2b9a0"), rod = T - 70
        for j in [-1.0, 1] {
            let o = w.x + j * (w.half + 108), i = w.x + j * (w.half - 62); func q(_ k: Double, _ y: Double) -> String { "\(lerp(o, i, k)) \(y)" }
            s += P("M\(q(0, rod))L\(q(1, rod))Q\(q(1.02, T + 520)) \(q(0.52, B - 330))Q\(q(0.78, B - 130)) \(q(0.8, F - 60))Q\(q(0.6, F - 46)) \(q(0.4, F - 58))T\(q(-0.06, F - 56))Q\(q(0.02, B - 180)) \(q(0.05, B - 330))Q\(q(-0.02, T + 500)) \(q(0, rod))Z", cu, line, edge)
            s += P("M\(q(0.3, rod + 30))Q\(q(0.34, T + 520)) \(q(0.22, B - 370))M\(q(0.66, rod + 30))Q\(q(0.7, T + 480)) \(q(0.38, B - 370))M\(q(0.3, B - 290))Q\(q(0.4, B - 60)) \(q(0.36, F - 92))", nil, 5, cl)
            s += P("M\(q(0, B - 338))Q\(q(0.3, B - 316)) \(q(0.56, B - 338))", nil, 22, c("#c49c86"))
        }
        let pole = c("#a58771"); s += P("M\(x - 150) \(rod)H\(X + 150)", nil, 18, pole) + E(x - 156, rod, 17, 17, pole) + E(X + 156, rod, 17, 17, pole)
        // 搁板与画
        let h = shelf; for (dx, wd, ht, col) in [(-190.0, 44.0, 168.0, "#d9b3a0"), (-146, 36, 142, "#e9d7bd"), (-110, 50, 184, "#b9c0a8")] { s += R(h.x + dx, h.y - ht, wd, ht, c(col), 5, 5, edge) }
        s += P(poly((h.x - 50, h.y - 8), (h.x + 2, h.y - 160), (h.x + 38, h.y - 148), (h.x - 8, h.y)), c("#dcc6b4"), 5, edge)
        let px = h.x + 152, py = h.y; s += P("M\(px) \(py - 80)Q\(px - 74) \(py - 130) \(px - 66) \(py - 204)Q\(px - 6) \(py - 170) \(px) \(py - 80)Q\(px + 4) \(py - 190) \(px + 62) \(py - 222)Q\(px + 84) \(py - 140) \(px) \(py - 80)Q\(px + 70) \(py - 138) \(px + 118) \(py - 118)Q\(px + 92) \(py - 66) \(px) \(py - 80)", c("#9fae8b"), 5, c("#7f9070"))
        s += P(poly((px - 52, py - 88), (px + 52, py - 88), (px + 38, py), (px - 38, py)), c("#d6a994"), 5, edge) + R(h.x - 250, h.y, 500, 24, c("#c9ab8f"), 8, 5, edge)
        let q = picture; s += R(q.x - 190, q.y - 240, 380, 460, c("#cdb195"), 10, 5, edge) + R(q.x - 158, q.y - 208, 316, 396, c("#faf3e7")) + E(q.x + 48, q.y - 84, 46, 46, c("#ebc3a4"))
        s += P("M\(q.x - 158) \(q.y + 90)Q\(q.x - 70) \(q.y - 40) \(q.x + 20) \(q.y + 62)T\(q.x + 158) \(q.y + 34)V\(q.y + 188)H\(q.x - 158)Z", c("#c3cbb4")) + P("M\(q.x - 158) \(q.y + 142)Q\(q.x - 20) \(q.y + 60) \(q.x + 158) \(q.y + 128)V\(q.y + 188)H\(q.x - 158)Z", c("#abb898"))
        // 落地灯
        let l = lamp, by = F + 40; if L.lamp > 0.02 { s.marks.append(Mark(path: CGPath(ellipseIn: CGRect(x: l - 880, y: -770, width: 1760, height: 1600), transform: nil), glow: L.lamp)) }
        s += E(l, by + 8, 92, 22, ink, alpha: 0.1) + P("M\(l) 60V\(by)", nil, 17, edge) + P("M\(l) 60V\(by)", nil, 7, c("#c9ab8f")) + E(l, by, 74, 17, c("#c9ab8f"), line, edge)
        return s + P("M\(l - 76) -112H\(l + 76)L\(l + 122) 72Q\(l) 92 \(l - 122) 72Z", mix(c("#ecd6bb"), RGB(255, 226, 168), L.lamp), line, edge)
    }

    /// 窝。d：0 蓬松，1 有猫压着
    static func bedBack(_ o: Thing, _ L: Light, _ d: Double) -> Art {
        let x = o.x!, y = World.screen(o.z), T = y - 176 + 16 * d
        var s = E(x, y + 96, 575, 34, ink, alpha: 0.11)
        s += P("M\(x - 545) \(y + 20)C\(x - 585) \(T + 70) \(x - 440) \(T) \(x - 300) \(T + 6)Q\(x) \(T - 26 + 22 * d) \(x + 300) \(T + 6)C\(x + 440) \(T) \(x + 585) \(T + 70) \(x + 545) \(y + 20)Z", L.bed("#b7c5a6"), line)
        s += P("M\(x - 462) \(y + 6)C\(x - 470) \(y - 84) \(x - 250) \(y - 106 + 6 * d) \(x) \(y - 106 + 6 * d)S\(x + 470) \(y - 84) \(x + 462) \(y + 6)Q\(x) \(y + 130) \(x - 462) \(y + 6)Z", L.bed("#93a383"), line)
        s += P("M\(x - 446) \(y + 6 + 6 * d)Q\(x - 250) \(y - 58 + 30 * d) \(x) \(y - 62 + 46 * d)T\(x + 446) \(y + 6 + 6 * d)Q\(x) \(y + 128) \(x - 446) \(y + 6 + 6 * d)Z", L.bed("#f2e6d3"))
        if d > 0.05 { s += P("M\(x - 290) \(y + 2)Q\(x - 250) \(y + 20) \(x - 190) \(y + 22)M\(x + 300) \(y - 2)Q\(x + 250) \(y + 16) \(x + 180) \(y + 20)", nil, 5, L.bed("#d3bfa6"), alpha: clamp(d * 1.4)) }
        return s
    }
    static func bedFront(_ o: Thing, _ L: Light, _ d: Double) -> Art {
        let x = o.x!, y = World.screen(o.z), m = y + 34 + 10 * d, e = 8 * d
        return P("M\(x - 545) \(y + 14)C\(x - 540) \(y - 26) \(x - 478) \(y - 30) \(x - 456) \(y + 2)Q\(x - 300) \(m) \(x) \(m + 4)T\(x + 456) \(y + 2)C\(x + 478) \(y - 30) \(x + 540) \(y - 26) \(x + 545) \(y + 14)C\(x + 560 + e) \(y + 92) \(x + 330) \(y + 118) \(x) \(y + 118)S\(x - 560 - e) \(y + 92) \(x - 545) \(y + 14)Z", L.bed("#c6d2b5"), line)
            + P("M\(x - 372) \(y + 42)q-14 18 -10 40M\(x + 372) \(y + 42)q14 18 10 40M\(x - 130) \(m + 24)q-6 14 -3 30M\(x + 130) \(m + 24)q6 14 3 30", nil, 5, L.bed("#a3ab91"))
    }
    /// 纸箱：近边比远边宽一点，看得见里面
    static func boxBack(_ o: Thing, _ L: Light) -> Art {
        func c(_ s: String) -> RGB { L.p(hex(s)) }
        let x = o.x!, w = o.w, i = w - 30, yb = World.screen(o.z - o.d), yf = World.screen(o.z + o.d), H = o.walls, tb = yb - H
        var s = E(x, yf + 6, w + 46, 26, ink, alpha: 0.11) + P(poly((x - i, tb), (x + i, tb), (x + i, yb), (x - i, yb)), c("#b9937b"), line)
        for j in [-1.0, 1] { s += P(poly((x + j * i, yb), (x + j * i, tb), (x + j * w, yf - H), (x + j * w, yf)), c("#a98370"), line) }
        s += P(poly((x - i, yb), (x + i, yb), (x + w, yf), (x - w, yf)), c("#9d7966"))
        return s + P(poly((x - i, tb), (x - i - 14, tb - 58), (x + i + 14, tb - 58), (x + i, tb)), c("#e6d3ba"), line)
    }
    static func boxFront(_ o: Thing, _ L: Light) -> Art {
        func c(_ s: String) -> RGB { L.p(hex(s)) }
        let x = o.x!, a = x - o.w, b = x + o.w, yf = World.screen(o.z + o.d), t = yf - o.walls, m = c("#b08a76")
        var s = P(poly((a, t), (b, t), (b, yf), (a, yf)), c("#d6bb9d"), line) + E(x, yf - 34, 17, 13, m)
        for (dx, dy) in [(-22.0, -50.0), (-8, -59), (8, -59), (22, -50)] { s += E(x + dx, yf + dy, 7, 7, m) }
        for i in 0..<Int(9 * o.wear + 0.6) { let u = x + [-250.0, 190, -90, 300, -330, 110, -180, 250, 355][i % 9], v = t + 66 + Double(i * 17 % 26); s += P((0..<3).map { "M\(u + Double($0) * 13) \(v)q-5 18 -13 \(34 - Double($0) * 5)" }.joined(), nil, 4, m) } // 一把抓三道
        return s + P("M\(a) \(t)L\(b) \(t)L\(b + 10) \(t + 52)Q\(x + 60) \(t + 60) \(a - 10) \(t + 52)Z", c("#eddcc5"), line)
    }
}
