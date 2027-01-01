// 单练：不经过大脑，直接让身体做一个动作。只给调试用，他过日子时用不到这里
import Foundation
import PixBody
import PixCat
import PixCore
import class PixCore.Thing

/// 动作要对着什么：没写的不用东西
private let AT: [(id: String, kinds: String)] = [("butterfly", "butterfly firefly stare chatter catchFly"), ("water", "drink"), ("spot", "startle"), ("mouse", "fetch"), ("ball", "playPounce playSit kickBall bat batHook stalk ambush touchPaw sniff probe"), ("treat", "crunch beg pawAt nose reachUp edgePaw watch swat treatPounce fidget"), ("tube", "lickTreat"), ("post", "claw cheek headButt"), ("cupboard", "pawDoor inspect askLook leadOn"), ("box", "dig jump"), ("low", "propped")]
private let HIGH: [String: Double] = ["crunch": 300, "beg": 760, "pawAt": 420, "nose": 360, "reachUp": 620, "swat": 320, "treatPounce": 620, "fidget": 800, "watch": 420]
private let WHY = ["asleep": "他睡着", "not-asleep": "要先睡着", "no-room": "地方不够", "out-of-reach": "够不着", "no-target": "没有目标", "wrong-pose": "姿势接不上", "unknown-kind": "身体不认识", "superseded": "被换掉"]
/// 已经知道画坏、等重画的；画好一个删一个
private let REDRAW: Set<String> = []

public final class Drill {
    public struct Shot { public var kind, name: String, id = "", at = 0.0, end: Double? = nil, state = "正在做", why = "", pre = false }
    public private(set) var on = false, now: Shot?, log: [Shot] = [], key = ""
    public var loop = false, high: Double?, hurry = 0.5
    let room: Room; private var queue: [String] = [], tries = 0, n = 0, own: [String] = []
    private static let cards = Dictionary(uniqueKeysWithValues: CARDS.map { ($0.id, $0) })
    public init(_ room: Room) { self.room = room }
    private var body: CatBody { room.body }; private var world: World { room.world }; private var life: Life { body.life }

    /// 停下他自己的主意；还给他
    public func hold() { guard !on else { return }; on = true; room.cat.hold(true); body.told = { [weak self] in self?.watch($0) } }
    public func free() { guard on else { return }; on = false; body.told = nil; clear(); queue = []; now = nil; room.cat.hold(false) }
    private func clear() { for i in own { world.remove(i) }; own = [] }
    private func put(_ o: Thing) -> Thing { world.add(o); own.append(o.id); return o }
    private func ahead(_ d: Double) -> Double { max(1300, min(5700, body.x + body.dir * d)) }
    /// 把要用的东西摆到他面前
    private func place(_ k: String) -> Thing? {
        let deck = life.onAt(life.now), face = world.surfaces.first { $0.id == deck }, up = face?.y ?? 0
        switch AT.first(where: { $0.kinds.split(separator: " ").contains { $0 == k } })?.id ?? Self.cards[k]?.needs {
        case nil: return nil
        case "ball": let o = world.get("ball")!; o.x = ahead(["playPounce", "ambush", "stalk"].contains(k) ? 700 : 260); o.h = up + o.r; o.z = face?.z ?? 60; o.on = face?.id; o.vx = 0; o.vh = 0; o.held = false; return o // 放在他脚下这一层
        case "treat" where k == "edgePaw": let o = PixCore.Room.treat(3000, 296), low = world.get("low")!; o.held = false; o.z = low.z; o.on = "low"; return put(o)
        case "treat": let o = PixCore.Room.treat(ahead(k == "watch" ? 700 : 300), (high ?? HIGH[k] ?? 380) + up); o.yours = true; return put(o) // 当是你举着
        case "tube": let o = PixCore.Room.tube(ahead(300), (high ?? 380) + up); o.yours = true; return put(o)
        case "butterfly": let o = world.get("butterfly") as! Moth, night = k == "firefly"; if !o.here || o.night != night || (o.x! - body.x) * body.dir < 0 || abs(o.x! - body.x) > 1100 { o.come(from: ahead(1050), dir: body.dir, near: body.x, night: night) } else { o.stay(35) }; return o // 从画面边上飞进来，不凭空出现
        case let id?: return world.get(id) } }
    public func play(_ k: String) { hold(); clear(); if now?.state == "正在做" { now!.state = "换掉了" }; queue = []; tries = 0; key = k; send(k) }
    public func again() { if !key.isEmpty { play(key) } }
    private func send(_ kind: String) {
        let part = kind.split(separator: ":").map(String.init), k = part[0], c = Self.cards[k]!, o = place(k); n += 1; body.refresh(); if let o { body.know(o); if o.toy { life.ballId = o.id } }
        let i = Intent("drill\(n)", k, objectId: o?.id); i.manner = .init(v: 1, hurry: hurry, dare: 1, fail: false)
        if part.count > 1 { i.on = part[1] } else if k == "dash" { i.route = body.route() } else if c.target == "place" || k == "fetch", k != "leadOn" { i.x = (body.x > 3300 ? 2200 : 4600) / 1000 }
        let r = life.submit(i); var s = Shot(kind: kind, name: Self.title(kind), id: i.id, at: life.now, pre: kind != key)
        if r.status == .rejected { let why = r.reason ?? ""; tries += 1; if tries <= 3, let p = need(k, why) { queue.insert(kind, at: 0); return send(p) }; s.state = "做不了"; s.why = WHY[why] ?? why }
        now = s; log.insert(s, at: 0); if log.count > 8 { log.removeLast() } }
    /// 做不了的时候，先做什么就行了
    private func need(_ k: String, _ why: String) -> String? {
        let on = life.onAt(life.now); if why == "not-asleep" { return "curl" }; if AT[0].kinds.contains(k) && why == "out-of-reach" { return "stare" }
        if k == "askLook" { return on == "floor" ? "leadOn" : "go:floor" }; if Self.cards[k]!.lip && on == "floor" { return "go:low" }
        if why.contains("box") || why.contains("nook") { return "jump" }; if why == "no-room" || why == "out-of-reach" || why == "unknown-surface" { return "go:floor" }; return nil }
    private func watch(_ all: [Report]) { for e in all where e.id == now?.id {
        now!.end = life.now; now!.state = e.done ? "做完了" : "中途停了"; now!.why = WHY[e.why] ?? e.why; if !log.isEmpty { log[0] = now! }
        if !queue.isEmpty { send(queue.removeFirst()) } else if loop && e.done { tries = 0; send(key) }; return } }

    /// 做到第几秒、整段多长
    public var clock: (t: Double, whole: Double) { guard let s = now else { return (0, 1) }; return ((s.end ?? life.now) - s.at, Self.cards[String(s.kind.split(separator: ":")[0])]!.sec) }
    private static let DECK = ["low": "上矮台", "mid": "上高台", "counter": "上柜顶", "floor": "下到地面"]
    public static func title(_ k: String) -> String { let p = k.split(separator: ":").map(String.init); if p.count > 1 { return DECK[p[1]]! }; let c = cards[k]!; return c.name + (c.over ? "（叠加）" : "") + (REDRAW.contains(k) ? "（等重画）" : "") }
    /// 按钮分组：从动作表里现查，表里加了动作这里就会多出来
    public static let groups: [(name: String, kinds: [String])] = {
        func any(_ s: String) -> (Card) -> Bool { let all = Set(s.split(separator: " ").map(String.init)); return { all.contains($0.id) } }
        let G: [(String, (Card) -> Bool)] = [
            ("走动", { $0.target == "place" || any("go leave outing jump dash sneak")($0) }), ("睡觉", { $0.from.first == "sleep" || any("sleep curl rouse doze")($0) }),
            ("歇着", { $0.lip || any("stand sit lie loaf rest wake resettle huddle roll belly duck peek")($0) }), ("吃和要", any("crunch beg lickTreat pawAt reachUp edgePaw nose meow askLook leadOn")),
            ("玩和捕猎", { $0.needs == "ball" || any("stalk ambush probe balk swat touchPaw claw dig dabDown butterfly firefly bat batHook tailWatch playful treatPounce catchFly chatter")($0) }),
            ("洗和伸展", { c in ["wash", "lickP", "lickS", "lickL", "scratch", "stretch", "foreS", "legS", "yawn", "archBack"].contains { c.id.hasPrefix($0) } }), ("看和闻", any("observe inspect glimpse watch stare lookYou slowBlink around lookDown sniff listen windowWatch glance cheek")),
            ("对你的反应", any("hail pet annoyed warm leanIn itch twistAway acknowledge easy curt deaf busy")), ("其余", { _ in true })]
        var used = Set<String>(); return G.map { g in (g.0, CARDS.filter { !used.contains($0.id) && g.1($0) && used.insert($0.id).inserted }.flatMap { $0.id == "go" ? ["go:low", "go:mid", "go:counter", "go:floor"] : [$0.id] }) }.filter { !$0.1.isEmpty } }()
}
