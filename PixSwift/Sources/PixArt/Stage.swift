import CoreGraphics
import Foundation
import PixCore

/// 一片画：在多靠外的地方，长什么样。key 没变就不用重画，只挪位置、改明暗；nil 是每次都可能变
public struct Piece { public let id: String, key: String?, z, h: Double; public var at = CGPoint.zero, alpha = 1.0; public let art: () -> Art
    /// 摆到位的样子
    public var placed: Art { var a = art().moved(at.x, at.y); for i in a.marks.indices { a.marks[i].alpha *= alpha }; return a } }

/// 他在哪一间。家里有窗有东西；别的都是单独一间空屋，只有他和一张背景，镜头不动。加一间：这里一行、Scenery 里一张背景
/// 从左到右就是这个次序，手指一滑换到隔壁
public enum Place: String, CaseIterable { case kitchen, home, gym
    public var name: String { switch self { case .kitchen: "厨房"; case .home: "家"; case .gym: "练习室" } }
    public func next(_ d: Int) -> Place? { let i = Self.allCases.firstIndex(of: self)! + d; return Self.allCases.indices.contains(i) ? Self.allCases[i] : nil }
    /// 地面在屏幕从上往下几成的地方。厨房上面要放菜谱，他靠下站
    public var ground: Double { self == .kitchen ? 0.93 : 0.8 }
    var backdrop: ((Light) -> Art)? { switch self { case .home: nil; case .gym: Scenery.gym; case .kitchen: Scenery.kitchen } } }

/// 把世界摆成一叠画。谁挡谁只看 z，同一个 z 看高低，没有别的规则
public enum Stage {
    /// dent 窝被压下去多少；cat 猫在哪，nil 是没有猫
    public static func pieces(_ world: World, hour: Double, cat: Double, dent: Double, open: Bool = false, place: Place = .home) -> [Piece] {
        let L = Light(hour: hour), now = "\(L.h)", t = world.t
        var all = open ? [] : place.backdrop.map { f in [Piece(id: place.rawValue, key: now, z: -1e4, h: 0) { f(L) }] } ?? [Piece(id: "sky", key: now, z: -1e4, h: 0) { Scenery.outside(L) }] + Scenery.alive(L, t, hour) + [Piece(id: "room", key: now, z: -1e4, h: 0) { Scenery.room(L) }]
        for o in world.things {
            if o.walls > 0 { // 有两堵墙的，猫在中间：分成远近两片
                let bed = !o.nook, key = now + (bed ? "\((max(dent, 0.6 * o.wear) * 100).rounded())" : "\((o.wear * 50).rounded())"), dent = max(dent, 0.6 * o.wear) /* 起来以后坑还在，慢慢才鼓回去 */, k = (cat - o.x!) / o.w // 窝是圆的，越往两头，靠外的边越收回去
                all.append(Piece(id: o.id + "Back", key: key, z: o.z - o.d, h: 0) { bed ? Scenery.bedBack(o, L, dent) : Scenery.boxBack(o, L) })
                all.append(Piece(id: o.id + "Front", key: key, z: o.z + o.d * (bed ? sqrt(max(0, 1 - k * k)) : 1), h: 0) { bed ? Scenery.bedFront(o, L, dent) : Scenery.boxFront(o, L) }); continue
            }
            guard let x = o.x else { continue }; let y = World.screen(o.z, o.h), z = o.yours ? 1e4 : o.z // 在你手里，隔着屏幕，最靠外
            if let k = o as? Knock { if t < k.t + 0.7 { all.append(Piece(id: o.id, key: nil, z: z, h: o.h, at: CGPoint(x: x, y: y)) { Props.ripple(k, t).lit(L.p) }) }; continue }
            guard let look = Props.looks[o.look] else { continue }
            all.append(Piece(id: o.id, key: o is Moth ? nil : now + "\(o.open ?? false) \(o.left) \(x < cat) \(o.loose ? "\(x.rounded()) \(o.h.rounded())" : "") \((o.wear * 50).rounded())", z: z, h: o.h, at: CGPoint(x: x, y: y)) { let a = look(o, cat); return o is Moth ? a : a.lit(L.p) }) // 飞虫自己发亮，不过灯光
        }
        return all.enumerated().sorted { let (a, b) = ($0.1, $1.1); return a.z.rounded() != b.z.rounded() ? a.z.rounded() < b.z.rounded() : a.h != b.h ? a.h < b.h : $0.0 < $1.0 }.map { $0.1 }
    }
    /// 架上那样东西的小图
    public static func icon(_ kind: String) -> Art? { Props.looks[kind].flatMap { f in Room.make(kind, 0, 0).map { f($0, kind == "tube" ? 900 : -900) } } }
    /// 按钮上的小图：三间屋子和一个猫铃铛
    public static func badge(_ name: String) -> Art? { Scenery.badges[name] }
    /// 小图取哪一块：太长的只取靠近东西本身的那头
    public static func crop(_ a: Art) -> CGRect { let b = a.box; return b.height > 300 ? CGRect(x: -80, y: -120, width: 200, height: 190) : b }
    /// 这样东西画在屏幕上占的框，点东西用
    public static func box(_ o: Thing) -> CGRect? { guard let x = o.x, let look = Props.looks[o.look] else { return nil }; return look(o, 0).moved(x, World.screen(o.z, o.h)).box }
}
