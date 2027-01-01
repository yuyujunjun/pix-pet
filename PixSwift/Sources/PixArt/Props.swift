import CoreGraphics
import Foundation
import PixCore

/// 每样东西长什么样，按 look 查。原点是它自己的位置；摆在哪、谁挡谁不归这里管
enum Props {
    static func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ c: String) -> Art { R(x, y, w, h, hex(c), r, line) }
    /// 能站的台面：w、d 半宽半深，top 多高，t 前沿多厚
    static func slab(_ w: Double, _ d: Double, _ top: Double, _ t: Double, _ lip: String, _ face: String) -> Art { box(-w, -0.35 * d - top, w * 2, 0.7 * d + t, 18, lip) + box(-w, -0.35 * d - top, w * 2, 0.7 * d, 18, face) }
    static func leg(_ o: Thing, rope: Bool) -> Art {
        let r = o.w, h = o.h, c = r * 0.28, t = h - o.top - 30, wood = P("M\(-r) \(t)V\(h)Q0 \(h + c * 2) \(r) \(h)V\(t)Z", rope ? "#dcb888" : "#d8c4ad", line)
        if !rope { return wood + P("M\(r * 0.45) \(t + 60)V\(h - 14)", nil, 5, hex("#bfa78e")) }
        let lo = h - 34, hi = t + 74, n = Int((lo - hi) / 15); var w = "" // 一圈一圈的绳子
        for i in 0...n { let y = hi + (lo - hi) * Double(i) / Double(n); w += "M\(5 - r) \(y - 4)Q0 \(y + c) \(r - 5) \(y - 4)" }
        func ring(_ y: Double) -> String { "M\(-r) \(y)Q0 \(y + c * 1.6) \(r) \(y)" }
        for i in 0..<Int(22 * o.wear) { let u = Double(i * 37 % 100) / 100, y = lo - 60 - u * 260, s = i % 2 == 0 ? 1.0 : -1; w += "M\(s * (r - 6 - Double(i * 13 % 24))) \(y)q\(s * (16 + Double(i * 7 % 14))) \(4 + i * 5 % 9) \(s * (20 + Double(i * 11 % 16))) \(22 + i * 3 % 16)" } // 挠出来的毛边
        return wood + P(w + "M14 \(lo - 120)q26 6 30 34M-20 \(lo - 250)q-22 10 -28 30", nil, 4, hex("#a97f52")) + P(ring(hi - 16) + ring(lo + 10), nil, line)
    }
    static let looks: [String: (Thing, _ cat: Double) -> Art] = [
        "ball": { o, _ in
            let r = o.r, q = r - 3.5, up = clamp(1 - (o.h - r) / 300), white = hex("#fff9ef")
            let skin = E(0, 0, q, q, hex("#f48b7e")) + P("M-43 -17Q0 8 43 -17L46 6Q0 32 -46 6Z", "#fff9ef") + P("M-43 -17Q0 8 43 -17M-46 6Q0 32 46 6", nil, 5)
            let shine = E(0, 0, 9, 6, white, alpha: 0.7).moved(CGAffineTransform(rotationAngle: -35 * .pi / 180).concatenating(CGAffineTransform(translationX: -17, y: -24)))
            return E(0, o.h - 2, r * lerp(0.7, 1, up), 11, ink, alpha: 0.16 * up) + skin.moved(CGAffineTransform(rotationAngle: o.x! / r)) + E(0, 0, q, q, nil, line) + shine }, // 滚了多远就转了多少
        "mouse": { o, _ in E(0, 38, 58, 9, ink, alpha: max(0, 0.14 - o.h / 3000)) + P("M50 14C84 22 78 -8 108 0", nil, 7, hex("#d98a80")) + P("M-66 18C-60 -14 -26 -34 8 -34C44 -34 58 -8 56 14C54 34 34 38 0 38C-34 38 -62 36 -66 18Z", "#9aa7b8", line) + E(-20, -26, 17, 17, hex("#e8b4ab"), line) + E(-44, 4, 5, 5, ink) + E(-66, 17, 6, 6, hex("#f58b7e")) },
        "water": { _, _ in E(0, 0, 92, 22, ink, alpha: 0.12) + P("M-76 -58C-72 -20 -60 8 -48 8H48C60 8 72 -20 76 -58Z", "#8fb3c9", line) + E(0, -58, 76, 20, hex("#d9ecf4"), line) + P("M-44 -56Q-16 -47 20 -51", nil, 6, hex("#ffffff")) },
        "tree": { o, _ in E(0, 34, 760, 62, ink, alpha: 0.10) + slab(o.w, o.d, 30, 30, "#cbb59f", "#efdcca") },
        "deck": { o, _ in let t = o.top - o.h, y = -t + 0.35 * o.d, w = o.w; return slab(w, o.d, t, t, "#cbb59f", "#efdcca") + P("M\(16 - w) \(y + 26)Q0 \(y + 32) \(w - 16) \(y + 26)", nil, 4, hex("#ae8075"), dash: [16, 13]) + E(0, -t, w - 46, 0.35 * o.d - 10, hex("#fbf1e4")) },
        "leg": { o, _ in leg(o, rope: false) }, "rope": { o, _ in leg(o, rope: true) },
        "cupboard": { o, _ in
            let wood = "#e6b988", body = E(0, 28, 284, 22, ink, alpha: 0.1) + P("M-226 4V30M226 4V30", nil, line) + box(-250, -312, 500, 322, 16, "#d9a877") + slab(o.w, o.d, o.top, 30, "#cf9d6b", "#f0cda2")
            func door(_ d: Double) -> Art { P("M\(d * 228) -284L\(d * 322) -258V22L\(d * 228) -12Z", wood, line) }; func knob(_ x: Double) -> Art { E(x, -144, 10, 10, hex("#fff3df"), line) }
            return body + (o.open == true ? box(-228, -284, 456, 272, 10, "#8a6246") + box(-150, -132, 120, 108, 14, "#e9c46a") + box(30, -104, 130, 80, 14, "#d9975f") + door(-1) + door(1) : box(-228, -284, 218, 272, 10, wood) + box(10, -284, 218, 272, 10, wood) + knob(-34) + knob(34))
        },
        "butterfly": { o, _ in
            guard let m = o as? Moth, m.here else { return Art() }
            if m.night { let r = 34 + 10 * sin(m.a * 4); return E(0, 0, r, r, hex("#e9f28a"), alpha: 0.3) + E(0, 0, 10, 10, hex("#f6ffb0")) }
            let wings = P("M0 0C-14 -46 -60 -44 -50 -10C-46 6 -20 8 0 0C-22 6 -40 26 -24 36C-10 42 0 18 0 0M0 0C14 -46 60 -44 50 -10C46 6 20 8 0 0C22 6 40 26 24 36C10 42 0 18 0 0", "#f2b36b", line)
            return (wings.moved(CGAffineTransform(scaleX: 0.35 + 0.65 * abs(sin(m.a * 11)), y: 1)) + P("M0 -18V20", nil, line)).moved(CGAffineTransform(rotationAngle: (m.vx > 0 ? 14 : -14) * .pi / 180))
        },
        "feather": { o, cat in let s = o.x! < cat ? -1.0 : 1 // 杆子从你手里伸下来，羽毛垂在头上
            return P("M0 -36C\(s * 30) -150 \(s * 120) -300 \(s * 260) -430", nil, 9, hex("#a9794f")) + P("M0 -40C-34 -20 -40 24 -16 46C0 30 2 0 0 -40Z", "#7fb0a6", 5) + P("M0 -40C34 -20 40 24 16 46C0 30 -2 0 0 -40Z", "#efb35f", 5) + P("M0 -44C-12 -10 -10 34 0 58C10 34 12 -10 0 -44Z", "#e58f6b", 5) },
        "paper": { o, _ in (P("M-30 -14L-12 -33L14 -34L33 -13L30 14L10 34L-16 31L-34 10Z", "#fbf6ea", line) + P("M-30 -14L-6 -8L14 -34M-6 -8L4 14L33 -13M4 14L10 34M4 14L-34 10", nil, 4, hex("#b9ad9a"))).moved(CGAffineTransform(rotationAngle: o.x! / o.r)) },
        "nip": { o, _ in E(0, 34, 40, 7, ink, alpha: max(0, 0.13 - o.h / 3000)) + P("M-34 -22Q0 -32 34 -22L38 28Q0 38 -38 28Z", "#b9cf9a", line) + P("M0 22V-6M0 6Q-20 4 -18 -14Q-2 -14 0 6M0 -2Q20 -4 18 -22Q2 -20 0 -2", "#6f9a63", 4) },
        "treat": { _, _ in box(-22, -15, 44, 30, 9, "#d9975f") },
        "tube": { o, cat in
            var s = P("M-9 -26L-34 -70V-290H34V-70L9 -26Z", "#f4d9a8", line) + P("M-27 -76V\(-80 - 150 * Double(o.left) / 14)H27V-76Z", "#e58f6b"); if o.left > 0 { s += E(0, -10, 13, 17, hex("#f0a27f"), line) }
            return s.moved(CGAffineTransform(rotationAngle: (o.x! < cat ? -72 : 72) * .pi / 180)) // 管口朝着他
        },
    ]
    /// 你敲的地方荡开两圈
    static func ripple(_ o: Knock, _ t: Double) -> Art {
        [0, 0.18].reduce(into: Art()) { s, d in let a = max(0, t - o.t - d) / 0.5; if a < 1 { s += E(0, 0, 20 + 90 * a, (20 + 90 * a) * (o.h > 30 ? 1 : 0.4), nil, 6, alpha: 0.35 * (1 - a)) } }
    }
}
