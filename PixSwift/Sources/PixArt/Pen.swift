import CoreGraphics
import Foundation

/// 颜色，0 到 255
public typealias RGB = SIMD3<Double>
func hex(_ s: String) -> RGB { let v = Int(s.dropFirst(), radix: 16)!; return RGB(Double(v >> 16), Double(v >> 8 & 255), Double(v & 255)) }
func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB { a + (b - a) * t }
let ink = hex("#231f20"), line = 7.0

/// 一笔：一条路径，填什么、描什么
public struct Mark {
    var path: CGPath, fill: RGB? = nil, stroke: RGB? = nil, width = 0.0, alpha = 1.0, dash: [CGFloat] = [], evenOdd = false
    var glow: Double? // 灯光那一团：中间亮、边上没有
    var at = CGAffineTransform.identity
}
/// 一幅小画：很多笔。原点是东西自己的位置
public struct Art {
    var marks: [Mark] = []
    static func + (a: Art, b: Art) -> Art { Art(marks: a.marks + b.marks) }
    static func += (a: inout Art, b: Art) { a.marks += b.marks }
    func moved(_ t: CGAffineTransform) -> Art { Art(marks: marks.map { var m = $0; m.at = m.at.concatenating(t); return m }) }
    func moved(_ x: Double, _ y: Double) -> Art { moved(CGAffineTransform(translationX: x, y: y)) }
    /// 过一遍灯光；描边的墨色不过
    func lit(_ f: (RGB) -> RGB) -> Art { Art(marks: marks.map { var m = $0; m.fill = m.fill.map { $0 == ink ? $0 : f($0) }; m.stroke = m.stroke.map { $0 == ink ? $0 : f($0) }; return m }) }

    /// 占多大一块
    public var box: CGRect { marks.reduce(.null) { $0.union($1.path.boundingBoxOfPath.insetBy(dx: -$1.width / 2 - 1, dy: -$1.width / 2 - 1).applying($1.at)) } }
    public func draw(in c: CGContext) {
        func col(_ q: RGB, _ a: Double) -> CGColor { CGColor(srgbRed: q.x / 255, green: q.y / 255, blue: q.z / 255, alpha: a) }
        c.setLineCap(.round); c.setLineJoin(.round)
        for m in marks where m.alpha > 0 {
            c.saveGState(); c.concatenate(m.at)
            if let g = m.glow {
                let b = m.path.boundingBox, s = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: [col(hex("#ffdf9f"), 0.5 * g), col(hex("#ffd9a0"), 0.2 * g), col(hex("#ffd9a0"), 0)] as CFArray, locations: [0, 0.45, 1])!
                c.translateBy(x: b.midX, y: b.midY); c.scaleBy(x: b.width / 2, y: b.height / 2); c.drawRadialGradient(s, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
            } else {
                if let q = m.fill { c.addPath(m.path); c.setFillColor(col(q, m.alpha)); c.fillPath(using: m.evenOdd ? .evenOdd : .winding) }
                if let q = m.stroke, m.width > 0 { c.addPath(m.path); c.setStrokeColor(col(q, m.alpha)); c.setLineWidth(m.width); c.setLineDash(phase: 0, lengths: m.dash); c.strokePath() }
            }
            c.restoreGState()
        }
    }
}

/// 用路径写法画一笔，和 SVG 的 d 一样
func P(_ d: String, _ fill: RGB?, _ width: Double = 0, _ stroke: RGB = ink, alpha: Double = 1, dash: [CGFloat] = [], evenOdd: Bool = false) -> Art { Art(marks: [Mark(path: path(d), fill: fill, stroke: width > 0 ? stroke : nil, width: width, alpha: alpha, dash: dash, evenOdd: evenOdd)]) }
func P(_ d: String, _ fill: String, _ width: Double = 0) -> Art { P(d, hex(fill), width) }
/// 椭圆：中心和两个半径
func E(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ fill: RGB?, _ width: Double = 0, _ stroke: RGB = ink, alpha: Double = 1) -> Art { Art(marks: [Mark(path: CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry), transform: nil), fill: fill, stroke: width > 0 ? stroke : nil, width: width, alpha: alpha)]) }
/// 方块：左上角、宽高、圆角
func R(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ fill: RGB?, _ r: Double = 0, _ width: Double = 0, _ stroke: RGB = ink) -> Art { let r = min(r, w / 2, h / 2); return Art(marks: [Mark(path: CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil), fill: fill, stroke: width > 0 ? stroke : nil, width: width)]) }
func poly(_ p: (Double, Double)...) -> String { "M" + p.map { "\($0.0) \($0.1)" }.joined(separator: "L") + "Z" }

/// 认 M L H V Q T C S A Z，小写是相对的
func path(_ d: String) -> CGPath {
    let p = CGMutablePath(), b = Array(d.utf8) + [0]; var i = 0, op: UInt8 = 0, at = CGPoint.zero, start = CGPoint.zero, hand = CGPoint.zero, last: UInt8 = 0
    func skip() { while b[i] == 32 || b[i] == 44 || b[i] == 10 { i += 1 } }
    func num() -> Double { skip(); return b.withUnsafeBufferPointer { q in q.baseAddress!.withMemoryRebound(to: CChar.self, capacity: b.count) { s in var e: UnsafeMutablePointer<CChar>?; let v = strtod(s + i, &e); let n = e! - UnsafeMutablePointer(mutating: s + i); precondition(n > 0, "路径写错了 \(d)"); i += n; return v } } }
    while true {
        skip(); if b[i] == 0 { return p }
        if b[i] >= 65 { op = b[i]; i += 1 }
        let rel = op >= 97, k = op & 0xDF, o = rel ? at : .zero
        func pt() -> CGPoint { let x = num(), y = num(); return CGPoint(x: o.x + x, y: o.y + y) }
        func mirror(_ ok: Bool) -> CGPoint { ok ? CGPoint(x: 2 * at.x - hand.x, y: 2 * at.y - hand.y) : at }
        switch k {
        case 77: at = pt(); start = at; p.move(to: at); op = rel ? 108 : 76
        case 76: at = pt(); p.addLine(to: at)
        case 72: at.x = o.x + num(); p.addLine(to: at)
        case 86: at.y = o.y + num(); p.addLine(to: at)
        case 81: hand = pt(); at = pt(); p.addQuadCurve(to: at, control: hand)
        case 84: hand = mirror(last == 81 || last == 84); at = pt(); p.addQuadCurve(to: at, control: hand)
        case 67: let a = pt(); hand = pt(); at = pt(); p.addCurve(to: at, control1: a, control2: hand)
        case 83: let a = mirror(last == 67 || last == 83); hand = pt(); at = pt(); p.addCurve(to: at, control1: a, control2: hand)
        case 65: // 只认正圆的弧
            var r = num(); _ = num(); _ = num(); let big = num() != 0, sweep = num() != 0, e = pt(), dx = e.x - at.x, dy = e.y - at.y, l = hypot(dx, dy); r = max(r, l / 2)
            let h = sqrt(max(0, r * r - l * l / 4)) * (big == sweep ? -1 : 1), c = CGPoint(x: (at.x + e.x) / 2 - dy / l * h, y: (at.y + e.y) / 2 + dx / l * h)
            p.addArc(center: c, radius: r, startAngle: atan2(at.y - c.y, at.x - c.x), endAngle: atan2(e.y - c.y, e.x - c.x), clockwise: !sweep); at = e
        case 90: p.closeSubpath(); at = start
        default: preconditionFailure("路径写错了 \(d)")
        }
        last = k
    }
}
