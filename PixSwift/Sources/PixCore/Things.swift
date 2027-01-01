import Foundation

/// 你敲的地方：响一下，二十秒内还算新鲜
public final class Knock: Thing { public internal(set) var t = -99.0; public override func live(_ dt: Double, _ w: World) { fresh = w.t < t + 20 } }
/// 飞虫：隔几分钟从画外飞进来，绕几圈再飞走；被碰到就吓跑
public final class Moth: Thing {
    public internal(set) var a = 0.0; var next = 100.0, stay = 35.0, side = 1.0, spot = 0.0
    public private(set) var night = false
    /// 对图时摆成某一刻的样子
    public func pose(_ a: Double, night: Bool) { here = true; self.a = a; self.night = night }
    /// 从画外飞进来，绕着 near 前面转
    public func come(from x0: Double, dir: Double, near cx: Double, night n: Bool) { here = true; a = 0; stay = 35; side = dir; x = x0; h = 700; night = n; spot = max(1900, min(4900, cx + 560 * dir)) }
    public func stay(_ s: Double) { stay = a + s }
    public override func live(_ dt: Double, _ w: World) {
        guard let c = w.get("cat") as? Cat, let cx = c.x else { return }
        a += dt
        if !here { if w.t < next { return }; come(from: c.dir > 0 ? 6000 : 300, dir: c.dir, near: cx, night: w.light < 0.35) }
        let out = a > stay, x0 = x!, s = x0 < cx ? -1.0 : 1, round = spot + 150 * sin(a * 0.5)
        let X = out ? x0 + side * 900 : (round - cx) * s < 480 ? cx + 480 * s /* 不往他脸上贴 */ : round, near = !out && abs(x0 - cx) < 410
        let H = out ? 1000 : 470 + 90 * sin(a * 0.9) + 50 * sin(a * 2.3) /* 在他头顶前上方，抬头看得见、蹿起来扑得到 */, k = min(1, dt * (out ? 1.4 : near ? 5 : 0.9))
        vx = (X - x0) * 0.9; x = x0 + (X - x0) * k; h += (H - h) * k
        if out, x! > 6400 || x! < -100 { here = false; vx = 0; next = w.t + 150 + 120 * abs(sin(w.t)) }
    }
    public override func feel(_ f: Fact) { if f.who !== self { stay = min(stay, a) } }
}

/// 房间里的一切。加一样东西就是加一行
public enum Room {
    static let tree = 3560.0, depth = -190.0 // 爬架正中；它在哪一层：前面是猫走的道，后面留一只猫的空
    public static func things() -> [Thing] {
        var out: [Thing] = [
            Thing("ball", "球", "rubber", x: 2830) { $0.h = 50; $0.r = 50; $0.loose = true; $0.bounce = 0.55; $0.roll = 1.1; $0.toy = true; $0.touch = [.paw: Touch(push: 0.8), .belly: Touch(push: 1), .nose: Touch(push: 0.5)] },
            Thing("mouse", "布老鼠", "cloth", x: 4760) { $0.h = 40; $0.r = 40; $0.loose = true; $0.bounce = 0.1; $0.roll = 4; $0.toy = true; $0.touch = [.paw: Touch(push: 0.7), .belly: Touch(push: 1), .mouth: Touch(push: 0.3), .nose: Touch(push: 0.3)] },
            Thing("bed", "窝", "cloth", x: 1340) { $0.z = -60; $0.w = 560; $0.d = 200; $0.walls = 70 },
            Thing("water", "水碗", "ceramic", x: 1960) { $0.z = 150; $0.w = 76; $0.d = 45; $0.top = 60; $0.drink = true; $0.solid = true; $0.touch = [.mouth: Touch(loud: 0.18, how: "lap")] },
            Thing("box", "纸箱", "card", x: World.end - 455) { $0.z = 55; $0.w = 455; $0.d = 245; $0.walls = 165; $0.nook = true; $0.touch = [.paw: Touch()] }, // 贴着屋子尽头
            Thing("tree", "爬架", "carpet", x: tree) { $0.z = depth; $0.w = 690; $0.d = 95; $0.top = 30; $0.gap = true; $0.solid = true },
        ]
        for (id, name, dx, dz, top) in [("low", "矮台", -337.0, 0.0, 280.0), ("mid", "高台", 337, -20, 640)] { out.append(Thing(id, name, "carpet", x: tree + dx) { $0.z = depth + dz; $0.h = top - 48; $0.w = 325; $0.d = 95; $0.flat = id; $0.top = top; $0.look = "deck"; $0.solid = true }) }
        for (n, (dx, dz, top, r)) in [(40.0, -20.0, 640.0, 36.0), (-520, 0, 280, 34), (-150, 0, 280, 34), (596, -20, 640, 44)].enumerated() { out.append(Thing("leg\(n)", "爬架腿", n == 3 ? "rope" : "wood", x: tree + dx) { $0.z = depth + dz; $0.h = 30; $0.w = r; $0.d = r; $0.top = top - 48; $0.look = n == 3 ? "rope" : "leg"; $0.solid = true }) } // 腿就在它撑着的那层台面正中底下
        return out + [
            Thing("post", "抓柱", "rope", x: tree + 596) { $0.z = 26; $0.h = 200; $0.top = 600; $0.r = 1; $0.host = "leg3"; $0.touch = [.paw: Touch(loud: 0.3, how: "claw")] },
            Thing("cupboard", "柜子", "wood", x: 2420) { $0.z = World.wall + 95; $0.w = 264; $0.d = 95; $0.flat = "counter"; $0.top = 336; $0.at = 2860; $0.open = false; $0.keeps = "food"; $0.solid = true; $0.touch = [.finger: Touch(flip: true, loud: 0.58, how: "swing"), .paw: Touch(loud: 0.4, how: "rub")] }, // 背贴后墙
            Moth("butterfly", "飞虫", "cloth", x: -400) { $0.z = 40; $0.h = 700; $0.r = 16; $0.flies = true; $0.here = false; $0.touch = [.paw: Touch(flee: true)] },
            Knock("spot", "你敲的地方", "floor", x: 3000) { $0.touch = [.finger: Touch(move: true, loud: 0.4)] },
            Thing("window", "窗边", "wood", x: 1260) { $0.z = World.wall; $0.h = 600; $0.at = 2180; $0.view = true },
            Thing("you", "你", "fur") { $0.person = true },
        ]
    }
    /// 架上的东西：想要就拿出来；吃的拿几个都行，玩具每样只有一个。加一样就是加一行，再在 Props 里画一张
    public static let shelf: [(kind: String, name: String, stuff: String, set: (Thing) -> Void)] = [
        ("tube", "猫条", "water", { $0.r = 16; $0.size = 0.3; $0.left = 14; $0.hand = true; $0.roll = 5; $0.touch = [.mouth: Touch(eat: true, loud: 0.1, how: "lap")] }), // 一直捏在手里，舔一口少一口；松手或舔完就往上收走
        ("treat", "冻干", "biscuit", { $0.r = 16; $0.size = 0.35; $0.bounce = 0.15; $0.roll = 5; $0.touch = [.mouth: Touch(eat: true, loud: 0.3, how: "bite"), .paw: Touch(push: 0.4)] }),
        ("feather", "逗猫棒", "cloth", { $0.r = 34; $0.hand = true; $0.toy = true; $0.touch = [.paw: Touch(loud: 0.12, how: "rustle")] }),
        ("paper", "纸团", "paper", { $0.r = 36; $0.bounce = 0.25; $0.roll = 2.2; $0.toy = true; $0.touch = [.paw: Touch(push: 1), .belly: Touch(push: 1), .nose: Touch(push: 0.4)] }),
        ("nip", "猫薄荷包", "cloth", { $0.r = 34; $0.bounce = 0.05; $0.roll = 6; $0.toy = true; $0.scent = true; $0.touch = [.paw: Touch(push: 0.5), .belly: Touch(push: 0.6), .mouth: Touch(push: 0.3), .nose: Touch(push: 0.1)] }),
    ]
    /// 拿一样在手里
    public static func make(_ kind: String, id: String? = nil, _ x: Double, _ h: Double) -> Thing? { shelf.first { $0.kind == kind }.map { q in Thing(id ?? kind, q.name, q.stuff, x: x) { $0.kind = kind; $0.look = kind; $0.h = h; $0.loose = true; $0.held = true; q.set($0) } } }
    public static func treat(_ x: Double, _ h: Double) -> Thing { make("treat", x, h)! }
    public static func tube(_ x: Double, _ h: Double) -> Thing { make("tube", x, h)! }
}
