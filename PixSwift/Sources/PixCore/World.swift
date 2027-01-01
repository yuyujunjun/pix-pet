import Foundation

public enum Part: String { case paw, mouth, nose, belly, head, finger, stroke, grip, release }
/// 被某个部位碰到会怎样：push 被推动，move 挪到碰的地方，eat 被吃掉，flip 开关一下，flee 吓跑，loud 多响，how 怎么响，stuff 碰到的那处材质不同时写，tire 多容易烦
public struct Touch { public var push = 0.0, move = false, eat = false, flip = false, flee = false, loud = 0.0, how = "hit", stuff: String?, tire = 0.0
    public init(push: Double = 0, move: Bool = false, eat: Bool = false, flip: Bool = false, flee: Bool = false, loud: Double = 0, how: String = "hit", stuff: String? = nil, tire: Double = 0) { self.push = push; self.move = move; self.eat = eat; self.flip = flip; self.flee = flee; self.loud = loud; self.how = how; self.stuff = stuff; self.tire = tire } }
/// 怎么碰的：拿到哪、多快松手、往哪推、从哪边
public struct How { public var x, h, z, vx, vh, side: Double?, push: (Double, Double)?
    public init(x: Double? = nil, h: Double? = nil, z: Double? = nil, vx: Double? = nil, vh: Double? = nil, side: Double? = nil, push: (Double, Double)? = nil) { self.x = x; self.h = h; self.z = z; self.vx = vx; self.vh = vh; self.side = side; self.push = push } }
public struct Fact { public let who: Thing, part: Part, thing: Thing, how: How, eaten: Double }

/// 房间里的一样东西。只写它是什么样，不写猫能拿它干什么（那在 Ways.swift）
open class Thing {
    public let id: String, name: String, stuff: String
    /// 画成什么样；是哪一种东西。不写就按 id，从架上拿的几个同样的东西只有 id 不同
    public var look: String, kind: String
    /// 在哪：x 左右（“你”没有位置），z 前后、越大越靠外，h 离地；w、d 占地的半宽和半深
    open var x: Double?
    public var z = 60.0, h = 0.0, w = 0.0, d = 0.0, r = 0.0
    public var vx = 0.0, vh = 0.0, on: String?, px: Double?
    /// flat 顶面能站时叫什么、top 多高；walls 左右两堵墙多高；nook 钻得进去；at 猫该站哪
    public var flat: String?, top = 0.0, walls = 0.0, nook = false, at: Double?, solid = false
    public var loose = false, bounce = 0.0, roll = 0.0, toy = false
    public var keeps: String?, open: Bool?, gap = false, drink = false, view = false, flies = false, here = true /* 在不在场：飞走了、还没来就是不在，谁都当没有它 */, fresh = false, person = false, itself = false, scent = false
    /// 吃的：size 多大一份，left 分几口，hand 只能拿在手里
    public var size = 0.0, left = 0, total = 0, hand = false
    /// 他留下的痕迹有多深，0 没有，1 满了。留多少、多久复原看材质
    public var wear = 0.0, host: String? // host：它是哪样东西的一部分，痕迹留在那样上
    /// 在爪子边：没人举着，或者举得贴近地面
    public var low: Bool { !held || h - r < 90 }
    public var held = false, yours = false, gone = false, cornered = false, touch: [Part: Touch] = [:]
    public init(_ id: String, _ name: String, _ stuff: String, x: Double? = nil, _ set: (Thing) -> Void = { _ in }) { self.id = id; self.name = name; self.stuff = stuff; self.x = x; look = id; kind = id; set(self); if w == 0 { w = r }; if d == 0 { d = r } }
    open var hasBody: Bool { false }
    open func live(_ dt: Double, _ world: World) {}
    open func feel(_ f: Fact) {}
    open func hear(_ thing: Thing, _ loud: Double, _ t: Double, how: String, on: Thing?, stuff: String?, long: Double?) {}
}
public struct Surface { public let id: String?, thing: Thing, x0, x1, y, z, d: Double }
public struct Wall { public let x, h, z, d: Double, thing: Thing? }
public struct Spot { public var x, z: Double; public init(x: Double, z: Double) { self.x = x; self.z = z } }

/// 世界：东西怎么动，被碰了会怎样。猫也是里面的一样东西
public final class World {
    static let ground = 665.0, fast = 900.0
    public static let tilt = 0.35 // 往外一步，画面上低多少
    static var slope: Double { tilt }
    public static let wall = -440.0, end = 6240.0
    static let cat = (w: 280.0, d: 65.0, step: 60.0, tall: 420.0, slant: 0.33)
    /// 两头的墙在哪。屋子是 0 到 end；Mac 桌面上是他的地盘，把他提到别处时跟着挪
    public private(set) var left = 0.0, right: Double
    public func fence(_ from: Double) { let d = from - left; left += d; right += d; for o in things where !o.hasBody { if let x = o.x { o.x = min(right - 200, max(left + 200, x + d)) } } }
    var ends: [Wall] { [Wall(x: left + 60, h: 1e9, z: 0, d: 1e9, thing: nil), Wall(x: right, h: 1e9, z: 0, d: 1e9, thing: nil)] }
    let floor = Surface(id: nil, thing: Thing("floor", "地", "floor"), x0: -1e9, x1: 1e9, y: 0, z: 60, d: 1e9)
    /// 空间里的一点画在屏幕多高。只有这里换算
    public static func screen(_ z: Double, _ h: Double = 0) -> Double { ground + slope * z - h }
    public static func height(_ z: Double, _ y: Double) -> Double { ground + slope * z - y }

    public private(set) var things: [Thing], t = 0.0
    /// 对图时把钟拨到同一刻
    public func t0(_ v: Double) { t = v }
    public var light = 0.5, hour = 12.0
    public init(_ things: [Thing], right: Double = World.end) { self.things = things; self.right = right }
    public func get(_ id: String) -> Thing? { things.first { $0.id == id } }
    public func add(_ o: Thing) { remove(o.id); things.append(o) }
    public func remove(_ id: String) { things.removeAll { $0.id == id } }

    public var surfaces: [Surface] { things.compactMap { o in o.flat.map { Surface(id: $0, thing: o, x0: o.x! - o.w, x1: o.x! + o.w, y: o.top, z: o.z, d: o.d) } } }
    public var walls: [Wall] { ends + things.filter { $0.walls > 0 }.flatMap { o in [o.x! - o.w, o.x! + o.w].map { Wall(x: $0, h: o.walls, z: o.z, d: o.d, thing: o) } } }
    /// 在谁的两堵墙中间
    public func within(_ o: Thing) -> Thing? { things.first { q in q.walls > 0 && abs(o.x! - q.x!) < q.w && abs(o.z - q.z) < q.d && o.h - o.r < q.walls } }
    struct Block { let x0, x1, z0, z1: Double; func holds(_ p: Spot) -> Bool { p.x > x0 && p.x < x1 && p.z > z0 && p.z < z1 } }
    /// 猫的中心进不去的地方：身子这么高的范围里有东西的，占地往外放一圈猫的大小
    var blocks: [Block] { things.filter { $0.solid && $0.h < Self.cat.tall && $0.top > Self.cat.step }.map { o in Block(x0: o.x! - o.w - Self.cat.w, x1: o.x! + o.w + Self.cat.w, z0: o.z - o.d - Self.cat.d, z1: o.z + o.d + Self.cat.d) } }
    /// 背后站得下猫的地方；离墙太近就没有
    public func behind(_ o: Thing) -> Spot? { let z = o.z - o.d - Self.cat.d - 10; return z >= Self.wall + Self.cat.d ? Spot(x: o.x ?? 0, z: z) : nil }
    /// 地面上从 a 到 b 最短怎么绕，返回中间要拐的点；直着能到是空的，到不了是 nil
    public func route(_ a: Spot, _ b: Spot) -> [Spot]? {
        let R = blocks, wall = R.filter { r in !r.holds(a) && !r.holds(b) } // 已经贴着它站着，就不拿它拦
        func hits(_ p: Spot, _ q: Spot, _ r: Block) -> Bool {
            var lo = 0.0, hi = 1.0
            for (s, d, m, n) in [(p.x, q.x - p.x, r.x0, r.x1), (p.z, q.z - p.z, r.z0, r.z1)] {
                if abs(d) < 1e-6 { if s <= m || s >= n { return false }; continue }
                let u = (m - s) / d, v = (n - s) / d; lo = max(lo, min(u, v)); hi = min(hi, max(u, v))
            }
            return hi - lo > 1e-6
        }
        var N = [a, b]
        for r in wall { for x in [r.x0 - 400, r.x0 - 1, r.x1 + 1, r.x1 + 400] { for z in [r.z0 - 1, r.z1 + 1] { let p = Spot(x: x, z: z); if !R.contains(where: { $0.holds(p) }) && p.z >= Self.wall + Self.cat.d { N.append(p) } } } }
        var cost = N.map { _ in Double.infinity }, from = N.map { _ in 0 }, left = Array(N.indices); cost[0] = 0
        while !left.isEmpty {
            let i = left.reduce(left[0]) { cost[$1] < cost[$0] ? $1 : $0 }
            if cost[i] == .infinity { return nil }; if i == 1 { break }; left.removeAll { $0 == i }
            for k in left {
                let dx = abs(N[k].x - N[i].x), dz = abs(N[k].z - N[i].z), c = cost[i] + hypot(dx, dz) + 4 * max(0, dz / Self.cat.slant - dx) // 太陡走不出来，宁可多绕
                if c < cost[k] && !wall.contains(where: { hits(N[i], N[k], $0) }) { cost[k] = c; from[k] = i }
            }
        }
        var out: [Spot] = [], i = from[1]; while i != 0 { out.insert(N[i], at: 0); i = from[i] }; return out
    }

    public func step(_ dt: Double) {
        t += dt
        for o in things where o.loose {
            if o.gone { o.h += 1900 * dt; if o.h > 1900 { remove(o.id) }; continue }
            if o.held { o.vx = 0; o.vh = 0; o.on = nil; continue }
            let was = o.h - o.r; o.x! += o.vx * dt; o.vh -= 2600 * dt; o.h += o.vh * dt
            let s = under(o, was)
            guard o.h - o.r <= s.y else { o.on = nil; continue }
            o.h = s.y + o.r; let hard = o.vh < -120
            if hard { sound(o, -o.vh / 900 * min(1, o.r / 50), on: s.thing); o.vx *= 0.65 } // 小东西落地轻；每弹一下，蹭掉一些往前的劲
            o.vh = hard ? -o.vh * o.bounce : 0; o.vx *= exp(-o.roll * dt); o.on = s.id
            if s.id == nil { o.z += (s.z - o.z) * min(1, 4 * dt) } else { o.z = s.z }; if abs(o.vx) < 8 { o.vx = 0 }
        }
        let L = things.filter { $0.loose && !$0.held && !$0.gone } // 两样东西占不了同一个地方：挤开，撞上就把劲儿传过去
        for a in L { for b in L where a !== b {
            let d = a.r + b.r - (b.x! - a.x!)
            if b.x! < a.x! || b.x! == a.x! && a.id > b.id || d <= 0 || abs(a.h - b.h) > a.r + b.r || abs(a.z - b.z) > 60 { continue }
            a.x! -= d / 2; b.x! += d / 2; let (p, q) = a.vx > -b.vx ? (a, b) : (b, a)
            if a.vx > b.vx + 90 { sound(p, (a.vx - b.vx) / 900, on: q) }
            if a.vx > b.vx { (a.vx, b.vx) = (b.vx * 0.8, a.vx * 0.8) }
        } }
        let W = walls
        for o in L {
            for w in W where o.h - o.r < w.h && abs(o.z - w.z) < w.d {
                let side = (o.px ?? o.x!) < w.x ? -1.0 : 1, x = w.x + side * o.r; if (o.x! - x) * side >= 0 { continue }
                if o.vx * side < 0 { sound(o, abs(o.vx) / 900, on: w.thing ?? floor.thing); o.vx *= -0.5 }; o.x = x
            }
            o.px = o.x
        }
        for o in things { if o.held { o.px = o.x } else if o.toy { o.cornered = W.contains { abs(o.x! - $0.x) < o.r + 45 && o.h - o.r < $0.h } } } // 贴着墙，往墙那边打没用
        for o in things { o.live(dt, self) }; mend(dt)
    }
    private func under(_ o: Thing, _ low: Double) -> Surface { var best = floor; for s in surfaces where o.x! > s.x0 && o.x! < s.x1 && abs(o.z - s.z) < s.d && low >= s.y - 1 && s.y > best.y { best = s }; return best }

    /// 材质决定留什么痕：挠一下、趴一分钟各留几成，过几天剩三成多。没写的材质不留
    static let marks: [String: (paw: Double, lie: Double, days: Double)] = ["rope": (0.005, 0, 12), "card": (0.03, 0, 30), "cloth": (0, 0.25, 0.25)]
    /// 猫在它身上使了劲：挠了几下、趴了几秒
    public func mark(_ o: Thing, paw: Double = 0, lie: Double = 0) { let o = o.host.flatMap(get) ?? o; if !o.loose, let m = Self.marks[o.stuff] { o.wear += (1 - o.wear) * min(1, m.paw * paw + m.lie * lie / 60) } }
    /// 过去了几秒，痕迹慢慢平复
    public func mend(_ s: Double) { for o in things where o.wear > 0 { o.wear *= exp(-s / 86400 / Self.marks[o.stuff]!.days) } }

    /// 响动只有这一个入口：谁响了，多大劲，怎么响，碰了什么。告诉所有听得见的，不留记录
    public func sound(_ thing: Thing, _ k: Double, _ how: String = "hit", on: Thing? = nil, stuff: String? = nil, long: Double? = nil) {
        let loud = min(1, k); if loud > 0.03 { for q in things { q.hear(thing, loud, t, how: how, on: on, stuff: stuff, long: long) } }
    }
    /// 松手：正下方最高的那一层就是它所在的前后，屏幕上的位置不变，然后直着掉
    private func drop(_ o: Thing) {
        let at = Self.screen(o.z, o.h); o.held = false; var best: Surface?
        for s in [floor] + surfaces where o.x! > s.x0 && o.x! < s.x1 && Self.height(s.z, at) - o.r >= s.y && s.y > (best?.y ?? -1) { best = s }
        if let s = best { o.h = Self.height(s.z, at); o.z = s.z } else { o.h = o.r; o.z = 60 }
    }
    /// 碰东西只有这一个入口，手和猫都走这里。结果由世界定，然后把事实告诉两边
    public func touch(_ who: Thing, _ part: Part, _ id: String, _ how: How = How()) {
        guard let o = get(id), !o.gone else { return }; let r = o.touch[part]; var bite = 0.0, noise = 0.0
        func place() { if let v = how.x { o.x = v }; if let v = how.h { o.h = v }; if let v = how.z { o.z = v } }
        switch part {
        case .grip: place(); o.on = nil; o.held = true; o.yours = !who.hasBody
        case .release:
            o.yours = false
            if o.hand { if who.hasBody { o.yours = true /* 他松了爪，还在你手里 */ } else { o.held = false; o.gone = true } } else if !o.loose { o.held = false } else { drop(o); if let v = how.vx { o.vx = Self.fast * tanh(v / Self.fast) }; if let v = how.vh { o.vh = Self.fast * tanh(v / Self.fast) } } // 越快越难再快
        default:
            guard let r else { return }; noise = r.loud; if part == .paw, who.hasBody { mark(o, paw: 1) }
            if r.push > 0, !o.held, let p = how.push { o.vx = max(-Self.fast, min(Self.fast, p.0 * r.push)); o.vh = max(0, min(Self.fast, p.1 * r.push)); noise = abs(o.vx) / 900 }
            if r.move { place(); (o as? Knock)?.t = t }
            if r.flip { o.open = !(o.open ?? false) }
            if r.eat { if o.total == 0 { o.total = max(1, o.left) }; bite = o.size / Double(o.total); if o.left > 1 { o.left -= 1 } else if o.hand { o.left = 0; o.gone = true } else { remove(id) } }
        }
        let f = Fact(who: who, part: part, thing: o, how: how, eaten: bite); who.feel(f); o.feel(f)
        if noise > 0 { sound(o, noise, r?.how ?? "hit", on: who, stuff: r?.stuff) } // 先知道是谁碰的，再听见响
    }
}
