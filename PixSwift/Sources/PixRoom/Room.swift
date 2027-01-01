// 屋子：时钟、镜头、手指、存档，把世界、猫、声音接起来。不碰屏幕怎么画，iPhone 和 Mac 共用
import Foundation
import PixArt
import PixBody
import PixCat
import PixCore
public typealias Thing = PixCore.Thing

/// 镜头：屏幕上看得见的那一块世界。跟着他走，头顶要出画面了就抬一点；你手里拿着东西时不动，让他过来
public struct Camera {
    public private(set) var left = 3000.0, top = 0.0, w = 2000.0, h = 1000.0, k = 0.2
    private var rise = 0.0, on = false
    mutating func fit(_ size: CGSize) { w = min(6300, max(1480, 1560 * size.width / size.height)); k = size.width / w; h = size.height / k }
    mutating func follow(x: Double, z: Double, h air: Double, held: Bool, ground: Double, dt: Double) {
        let go = max(-100, min(World.end + 20 - w, x - w / 2)), base = 665 - h * ground, lift = max(0, base - (0.35 * (z - 26) - air - 80)), u = on ? 1 - exp(-3.7 * dt) : 1
        if !held || !on { left += (go - left) * u }; rise += (lift - rise) * u; top = base - rise; on = true }
    mutating func aim(_ r: CGRect, _ px: Double) { left = r.minX; top = r.minY; w = r.width; h = r.height; k = px }
    /// 从屋子这头到那头正好铺满，底边就是地
    /// 桌面上，地盘两头各多露这么宽：他走到头，脑袋和尾巴也不被窗口切掉
    public static let rim = 200.0
    mutating func whole(_ s: CGSize, _ from: Double, _ right: Double) { left = from - Self.rim; w = right - from + 2 * Self.rim; k = s.width / w; h = s.height / k; top = 760 - h }
    public func world(_ p: CGPoint) -> (x: Double, y: Double) { (left + p.x / k, top + p.y / k) }
}

public final class Room {
    public let world: World, body: CatBody, cat: Cat, ear = Ear()
    public private(set) var camera = Camera(), dent = 0.0
    /// 测试时把钟拨到几点；手上轻轻一震；手里拿着什么
    public var clock: Double?, buzz: (Part) -> Void = { _ in }; public private(set) var hand: Thing?; private var lead = (x: 0.0, h: 0.0)
    private var me: Hand!, off = (0.0, 0.0), trail: [(t: Double, x: Double, y: Double)] = [], stroke: (x: Double, y: Double, d: Double)?
    /// 点到猫没有，由画法回答
    public var hitsCat: (Double, Double) -> Bool = { _, _ in false }

    /// open：没有墙的地方（Mac 桌面），整块地都在画面里，镜头不跟着他走；few：只摆这几样
    public let open: Bool
    public let place: Place
    public init(_ old: Save?, voices: URL? = nil, seed: Int32 = .random(in: 0..<1_000_000), few: Set<String>? = nil, place: Place = .home, right: Double = World.end) {
        world = World(PixCore.Room.things().filter { place == .home && few?.contains($0.id) ?? true }, right: right); self.place = place; open = few != nil; if open { for o in world.things { o.x = o.x.map { $0 * right / World.end } }; world.fence(old?.left ?? 0) }
        let lo = open ? world.left + 600 : 1900, hi = open ? world.right - 600 : 4900; body = CatBody(world: world, x: place != .home ? 3190 : max(lo, min(hi, old?.cat.x ?? (open ? (lo + hi) / 2 : 3000))), seed: seed); var z = UInt64(bitPattern: Int64(seed)) &+ 0x9E37; cat = Cat(body, { z = z &* 6364136223846793005 &+ 1442695040888963407; return Double(z >> 33) / Double(1 << 31) }) /* 同一个种子过出同一段日子，录片子要靠它 */; world.add(cat); world.add(ear); if let voices { ear.open(voices) }
        if let old { for q in old.world { if world.get(q.id) == nil, let k = q.kind, !world.things.contains(where: { $0.kind == k && $0.size == 0 }), let o = PixCore.Room.make(k, id: q.id, 0, 0) { o.held = false; world.add(o) }; if let o = world.get(q.id) { if o.loose { o.x = q.x; o.z = q.z; o.h = q.h; o.on = q.on }; o.open = q.open ?? o.open; o.wear = q.wear ?? 0 } }; back(old) }
        me = Hand { [unowned self] in buzz($0) } }
    public var hour: Double { clock ?? { let c = Calendar.current.dateComponents([.hour, .minute], from: .now); return Double(c.hour!) + Double(c.minute!) / 60 }() }
    /// 他现在想干嘛，给调试看
    public var note: String { cat.doing.map { "\($0.name) → \($0.thing.name)（第 \($0.step + 1) 步）" } ?? "闲着" }

    // ---------- 存档：整间屋子就这一份，App 和小组件共用 ----------
    public struct Save: Codable { public struct Item: Codable { var id: String, x: Double?, z: Double, h: Double, on: String?, open: Bool?, kind: String?, wear: Double? }
        public struct Him: Codable { var x: Double, h: Double, asleep: Bool, mind: Cat.Saved; private enum K: CodingKey { case x, h, asleep }
            init(x: Double, h: Double, asleep: Bool, mind: Cat.Saved) { self.x = x; self.h = h; self.asleep = asleep; self.mind = mind }
            public init(from d: Decoder) throws { let c = try d.container(keyedBy: K.self); x = try c.decode(Double.self, forKey: .x); h = try c.decodeIfPresent(Double.self, forKey: .h) ?? 0; asleep = try c.decodeIfPresent(Bool.self, forKey: .asleep) ?? false; mind = try Cat.Saved(from: d) }
            public func encode(to e: Encoder) throws { var c = e.container(keyedBy: K.self); try c.encode(x, forKey: .x); try c.encode(h, forKey: .h); try c.encode(asleep, forKey: .asleep); try mind.encode(to: e) } }
        public var at: Double, world: [Item], cat: Him, tidy: Bool?, left: Double? } // at 是毫秒，和网页版那份存档一个样，旧的接着用
    public func save() -> Data? { return try? JSONEncoder().encode(Save(at: Date.now.timeIntervalSince1970 * 1000, world: world.things.filter { $0.loose && !$0.held && !$0.gone && $0.size == 0 || $0.open != nil || $0.wear > 0.005 }.map { Save.Item(id: $0.id, x: $0.x, z: $0.z, h: $0.h, on: $0.on, open: $0.open, kind: $0.kind == $0.id ? nil : $0.kind, wear: $0.wear > 0.005 ? $0.wear : nil) }, cat: Save.Him(x: body.x, h: body.life.height, asleep: body.asleep, mind: cat.save()), tidy: tidy, left: open ? world.left : nil)) }
    /// 你回来时屋里已经收拾好：玩具归位，抓痕、坑都平了
    public var tidy = false
    private func clean() { for o in PixCore.Room.things() where o.loose { if let q = world.get(o.id), !q.held { q.x = o.x; q.h = o.h; q.z = o.z; q.vx = 0; q.vh = 0; q.on = o.on } }; for o in world.things { o.wear = 0 } }
    /// 藏起来再回来，和关掉再打开一样
    /// 离开的这阵他照样过：最后两分钟真的过一遍，球滚到哪、他窝在哪，都是他自己弄的
    public func back(_ s: Save) { tidy = s.tidy ?? false; let away = max(0, Date.now.timeIntervalSince1970 - s.at / 1000); cat.load(s.cat.mind, away: away); world.mend(away); let h = min(8, away / 3600); for o in world.things { world.mark(o, paw: 20 * h, lie: 1200 * h) } // 你不在的这几个钟头，按平常一小时挠几下、趴多久补上
        if away > 60 { let quiet = ear.mute, you = world.get("you"); world.remove("you") /* 你不在 */; ear.mute = true; world.hour = hour; for _ in 0..<Int(min(120, away) * 30) { world.step(1.0 / 30) }; ear.mute = quiet; if let you { world.add(you) }; if tidy { clean() } }; cat.greet() }

    /// 他从门那边跑进来。side：门在哪边，-1 左；镜头等他跑到了再跟。门那边没有地方（屋子尽头），就从另一边进
    public private(set) var coming: Double?; private var wait = 0.0
    public func enter(_ side: Double) { let mid = camera.left + camera.w / 2, out = camera.w / 2 + 900, edge = camera.w / 2 + 260; cat.hold(true); wait = 0
        let to = place == .home ? max(1100, min(5300, mid)) : 3060, from = side < 0 && mid - out < world.left ? mid + out : side > 0 && mid + out > world.right ? mid - out : mid + side * out
        body.arrive(from, right: to > from); let i = Intent("enter", "zoom"); i.x = to / 1000; _ = body.life.submit(i); coming = to
        for _ in 0..<240 where abs(body.x - mid) > edge { _ = body.step(1.0 / 60, world, cat) } } // 起跑那几步在门外就跑完了，门一开他正好露头

    // ---------- 每一拍 ----------
    public func step(_ dt: Double, size: CGSize) {
        world.hour = hour; world.light = 0.15 + 0.75 * max(0, sin(.pi * (hour - 5.5) / 14)); let d = min(0.1, dt), n = d > 0 ? max(1, Int(ceil(d * 30 - 0.05))) : 0 /* 一步最长三十分之一秒，匀着切；节拍差一丝不多切一步 */; for _ in 0..<n { ear.center = body.x; world.step(d / Double(n)) }
        if let o = hand, o.hand, o.yours, !o.gone { let k = 1 - exp(-dt * 20); world.touch(me, .grip, o.id, How(x: o.x! + (lead.x - o.x!) * k, h: o.h + (lead.h - o.h) * k)) } // 捏在手里的跟着手指走；被他抱住过，松爪后也这样荡回来
        if dt > 0 { let p = body.x + body.life.height; pace = max(abs(p - was) / dt, pace * exp(-dt * 3)); was = p }
        if let c = coming { wait += dt; if abs(body.x - c) < 130 || wait > 4 { coming = nil; if place == .home { cat.hold(false); cat.greet() }; body.fenced() } }
        camera.fit(size); if open { camera.whole(size, world.left, world.right); return }; camera.follow(x: place != .home ? 3000 : body.x, z: body.life.z, h: body.life.height, held: coming != nil || world.things.contains { $0.held }, ground: place.ground, dt: dt) }
    /// 窝被他压下去多少，0 到 1：站上去陷一点，身子放低才陷到底，慢慢陷、慢慢弹回
    public func sink(_ p: Pose, dt: Double) { let c = { max(0, min(1, $0)) } as (Double) -> Double, to = c((420 - abs(body.x - (world.things.first { $0.walls > 0 && $0.stuff == "cloth" }?.x ?? 1e9))) / 240) * (0.3 + 0.7 * c((258 - p.pelv.z) / 48)); dent += (to - dent) * (1 - exp(-dt * 5)) }
    /// 一秒算几次、画几次。睡着了减半；桌面上常年开着，平常三十，睡着十五
    public var rate: Int { let still = hand == nil && !world.things.contains { $0.loose && $0.vx != 0 }; if body.asleep && still { return open ? 15 : 30 }; if open && still && cat.resting && pace < 40 { return 20 }; return Self.saving || open && still && pace < 700 ? 30 : 60 }
    /// 系统开着低电量模式：省着画
    private static var saving: Bool { ProcessInfo.processInfo.isLowPowerModeEnabled }
    private var pace = 0.0, was = 0.0 // 他这会儿挪得多快，跑跳时才值得一秒六十帧

    // ---------- 手指：只能通过碰来影响屋子 ----------
    /// 把他提起来、放下；放下以后地盘从哪开始
    public func lift(_ on: Bool) { stroke = nil; world.touch(me, on ? .grip : .release, "cat") }
    public func fence(_ from: Double) { let w = world.right - world.left; world.fence(max(body.x - w + 360, min(body.x - 440, from))); body.fenced() } // 贴着边放，也整只收进来
    /// 手指（鼠标）底下是什么。全程序只在这里算：点、拖、滑、提起来都先问它
    public enum Hit: Equatable { case cat, loose(String), fixed(String), shelf(String), blank
        /// 一碰就算数的；别的要先看你是点还是滑
        public var live: Bool { switch self { case .cat, .loose, .shelf: true; case .fixed, .blank: false } } }
    public func pick(_ p: CGPoint) -> Hit { let (x, y) = camera.world(p)
        if let o = world.things.first(where: { $0.loose && hypot($0.x! - x, World.screen($0.z, $0.h) - y) < 90 }) { return .loose(o.id) }
        if hitsCat(x, y) { return .cat }
        return world.things.last { $0.touch[.finger] != nil && $0.id != "cat" && $0.id != "spot" && covers($0, x, y) }.map { .fixed($0.id) } ?? .blank }
    /// 你整个人来逗他：羽毛垂在他跟前，跟着手机走（Sway）。碰一下屏幕就收起来
    public private(set) var swaying = false; private var post = 0.0
    public func sway(_ on: Bool) { guard on != swaying else { return }
        if !on { swaying = false; if let o = hand { world.remove(o.id) }; trail = []; hand = nil; return }
        guard hand == nil, let o = PixCore.Room.make("feather", id: "feather#你", 0, 0) else { return }; world.add(o); swaying = true; hand = o; anchor(); lead = (post, 320); world.touch(me, .grip, o.id, How(x: post, h: 320)) }
    public func sway(x: Double, h: Double) { guard swaying else { return }; if abs(post - body.x) > 900 { anchor() }; lead = (post + x, max(40, 320 + h)) }
    private func anchor() { let d = body.x > 5200 ? -1.0 : body.x < 1500 ? 1 : cat.dir; post = body.x + d * 400 }
    public func down(_ p: CGPoint, _ t: Double, _ on: Hit? = nil) {
        sway(false); let (x, y) = camera.world(p)
        switch on ?? pick(p) {
        case .loose(let id): if let o = world.get(id) { off = (o.x! - x, World.screen(o.z, o.h) - y); hold(o, p, t) } // 抓在哪就从哪提起来
        case .cat: world.touch(me, .finger, "cat", How(side: x < body.x ? -1 : 1)); stroke = (x, y, 0)
        case .fixed(let id): world.touch(me, .finger, id, How(x: x, h: max(0, World.height(60, y))))
        case .shelf(let kind): take(kind, p, t)
        case .blank: world.touch(me, .finger, "spot", How(x: x, h: max(0, World.height(60, y)), z: max(60, min(600, 60 - World.height(60, y) / 0.35)))) } } // 什么都没点到，就是敲了敲那个地方
    /// 从架上拿一样。吃的要多少有多少；玩具每样只有一个，已经在屋里就收回手上，所以点一下架子就是收走
    public static var shelf: [(kind: String, name: String)] { PixCore.Room.shelf.map { ($0.kind, $0.name) } }
    public func take(_ id: String, _ p: CGPoint, _ t: Double) { sway(false); if let o = world.things.first(where: { $0.kind == id && $0.size == 0 }) { off = (0, 0); return hold(o, p, t) }
        guard let o = PixCore.Room.make(id, id: (1...).lazy.map { "\(id)#\($0)" }.first { world.get($0) == nil }, 0, 0) else { return }; world.add(o); off = (0, 0); hold(o, p, t) }
    public func move(_ p: CGPoint, _ t: Double) {
        if let o = hand, !o.yours, !o.hand { hand = nil } // 被他抢走了；捏着杆子的还在你手里
        if let o = hand, !o.gone { hold(o, p, t) }
        if let s = stroke { let (x, y) = camera.world(p), d = s.d + hypot(x - s.x, y - s.y), on = d > 200 && hitsCat(x, y); stroke = (x, y, on ? 0 : d); if on { world.touch(me, .stroke, "cat", How(side: x < body.x ? -1 : 1)) } } }
    /// 松手时手指走得多快，东西就带着多快飞出去；停住再松就直着掉。lost 是被来电抢走，当直着松手
    /// away 是放回架上
    public func up(_ t: Double, lost: Bool = false, away: Bool = false) {
        if away, let o = hand, o.yours, PixCore.Room.shelf.contains(where: { $0.kind == o.kind }) { world.remove(o.id); trail = []; hand = nil; return }
        if let o = hand, o.yours || o.hand { var how = How(); let p = trail.filter { t - $0.t < 0.09 }; if !lost, p.count > 1, let a = p.first, let b = p.last { let dt = max(0.12, b.t - a.t); how.vx = (b.x - a.x) / dt; how.vh = (b.y - a.y) / dt }; world.touch(me, .release, o.id, how) }
        trail = []; hand = nil; stroke = nil }
    private func hold(_ o: Thing, _ p: CGPoint, _ t: Double) { let q = camera.world(p), x = q.x + off.0, y = q.y + off.1, h = max(o.r, World.height(o.z, y)); lead = (x, h); if !(o.hand && hand === o) { world.touch(me, .grip, o.id, How(x: x, h: h)) }; hand = o; trail.append((t, x, -y)); if trail.count > 40 { trail.removeFirst(20) } }
    private func covers(_ o: Thing, _ x: Double, _ y: Double) -> Bool { Stage.box(o).map { $0.contains(CGPoint(x: x, y: y)) } ?? false }
}
/// 你的手，在世界里只会碰
private final class Hand: Thing { let buzz: (Part) -> Void; init(_ f: @escaping (Part) -> Void) { buzz = f; super.init("hand", "你的手", "fur") }; override func feel(_ f: Fact) { if f.part != .grip { buzz(f.part) } } }
