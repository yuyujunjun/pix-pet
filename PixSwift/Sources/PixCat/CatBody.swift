// 身体：把“做什么、对着谁”交给动画，把做成没有拿回来。怎么走、够不够得着都是动画自己判断
import Foundation
import PixBody
import PixCore
import class PixCore.Thing
import struct PixCore.Spot

/// 真猫六种叫声各有多长（秒），嘴就张多久
private let CRY = [1.9, 1, 0.46, 0.84, 0.74, 1.12]
/// 蹿起来、两只爪子一起合上的

public final class CatBody: Body {
    public private(set) var life: Life
    public private(set) var has: String?, why = ""
    private let world: World
    /// n 编号；kind 手头做的是什么
    private var n = 0, kind: String?, light = 1.0, ear: (x: Double, until: Double)?
    /// 走过去以后接着做的；别人眼里 new 就是 old；不用做就算做到的；要走到哪；领到哪
    private var then: (id: String, step: PixCore.Step, thing: Thing, manner: Manner)?, alias: (new: String, old: String)?, already: String?, aim: (id: String, to: Spot)?, led: (id: String, thing: Thing)?
    /// 从你手里抢到的，抱在胸口哪里；抱着的玩具；报过没抓着的那一回
    private var snatch: (o: Thing, x: Double, h: Double)?, hug: Hold?, grip = Grip(), miss: Hold?
    private var h: Double?, vh = 0.0, cozy = -1e9, purrAt = 0.0

    public init(world: World, x: Double = 3000, seed: Int32 = 1) {
        self.world = world; let b = world.things.first { $0.nook }
        life = Life(x: x, nook: b.map { ($0.id, $0.x!) }, space: P2(world.left + 420, world.right - 340), seed: seed, view: P2(0, 1000)); life.idleAt = .infinity
        life.setSurfaces(world.surfaces.map { Deck(id: $0.id!, x0: $0.x0, x1: $0.x1, y: $0.y, z: $0.z, d: $0.d) })
        life.turns = { [unowned world] a, b in (world.route(Spot(x: a[0], z: a[1]), Spot(x: b[0], z: b[1])) ?? []).map { P2($0.x, $0.z) } } // 地面上怎么绕由世界的占地算；台面上、箱子里不归它管
    }
    public var x: Double { life.x }
    /// 换到门外那一点，从头站起：他是跟着你从别的屋子过来的
    public func arrive(_ x: Double, right: Bool) { let old = life; life = Life(x: x, nook: world.things.first { $0.nook }.map { ($0.id, $0.x!) }, space: P2(min(x - 1, old.space[0]), max(x + 1, old.space[1])), seed: Int32(truncatingIfNeeded: n &* 31 &+ 7), view: P2(0, 1000), right: right); life.idleAt = .infinity; life.turns = old.turns
        life.setSurfaces(world.surfaces.map { Deck(id: $0.id!, x0: $0.x0, x1: $0.x1, y: $0.y, z: $0.z, d: $0.d) }); h = nil; vh = 0; snatch = nil; hug = nil; miss = nil; paws = []; trod = 0; stood = nil; cozy = -1e9; refresh(); for o in world.things { know(o) } }
    /// 地盘挪了
    public func fenced() { life.space = P2(world.left + 420, world.right - 340) }
    public var dir: Double { life.facing }
    public var asleep: Bool { life.asleep }
    private var z: Double { life.z }
    public var up: Double { let on = life.onAt(life.now); return world.surfaces.first { $0.id == on }?.y ?? 0 }
    private var onFloor: Bool { life.onAt(life.now) == "floor" }
    private var inBox: Bool { life.inBoxAt(life.now) }
    /// 在地面上，而且到了家具后面
    private var back: Bool { z < -240 && onFloor }
    /// 自己拿主意用的随机数，k 不同就互不相干
    private func luck(_ k: Int) -> Double { let v = sin(Double(n) * 12.9898 + Double(k) * 78.233) * 43758.5453; return v - v.rounded(.down) }
    private func name() -> String { n += 1; return "c\(n)" }
    /// 疯跑走哪：台面和地面打乱了连着跑，每次不一样
    public func route() -> [Intent.Leg] {
        let up = life.surfaces.enumerated().map { (luck($0.offset), $0.element.id) }.sorted { $0.0 < $1.0 }.prefix(2).map { Intent.Leg(on: $0.1) }
        return [Intent.Leg(x: luck(7) < 0.5 ? 2000 : 4700)] + up + [Intent.Leg(x: luck(8) < 0.5 ? 2300 : 4400)] }

    public func perform(_ step: PixCore.Step, _ thing: Thing, _ manner: Manner) -> String? { perform(step, thing, manner, at: nil) }
    /// at 进箱子是冲着里面哪一处去的
    private func perform(_ step: PixCore.Step, _ thing: Thing, _ manner: Manner, at: Double?) -> String? {
        if step == .behind { return walk(world.behind(thing)) }
        if back && !thing.gap /* 就在它背后，不用出来 */ && (thing.id != "cat" && thing.x != nil || step == .act("dash")) { return out(step, thing, manner) }
        if thing.loose, let box = world.within(thing), box.nook, !inBox { let id = perform("jump", box, manner, at: thing.x); if let id { then = (id, step, thing, manner) }; return id } // 隔着墙：先跳过去
        if step == .act("askLook") && !beside(thing) { why = "离得太远，甩头你也看不懂"; return nil }
        if step == .go(.floor) && onFloor && !inBox { already = name(); return already }
        if thing.toy { life.ballId = thing.id } // 现在玩的是哪一样
        let id = name(), kind: String; var on: String?, x: Double?, legs: [Intent.Leg] = []
        switch step {
        case .act(let a): kind = a; if a == "dash" { legs = route() }
        case .stay(let v): kind = v
        case .go(let d): kind = "go"; on = d == .itself ? thing.flat : d == .floor ? "floor" : world.surfaces.min { $0.y < $1.y }?.id ?? "nowhere"
        case .fetch(let to): kind = "fetch"; x = max(2150, min(4700, world.get(to)!.x!)) / 1000 // 叼到那样东西跟前
        case .behind, .any, .to, .pounce, .reach: return nil }
        let i = Intent(id, kind, objectId: thing.x == nil ? nil : thing.id); i.on = on; i.x = x; i.bx = at; i.route = legs; i.manner = .init(v: manner.v, hurry: manner.hurry, dare: manner.dare, fail: manner.fail) // 你在屏幕外，没有位置
        if kind == "jump" { if inBox { already = id; return id }; if let c = life.doing, c.kind == "jump", c.objectId == i.objectId { return c.id } } // 想进去，人已经在里面；正往里跳，接着这一跳
        if !submit(i) { return nil }; if kind == "leadOn" { led = (id, thing) }; return id }
    private func submit(_ i: Intent) -> Bool { let k = i.kind, r = life.submit(i); if r.status == .rejected { why = r.reason ?? ""; return false }; kind = k; played?(i.kind); return true }
    /// 什么动作能干什么、够不够得着，都由动作自己写明；挑哪个是大脑的事
    public func ways(_ step: PixCore.Step, _ thing: Thing) -> [Means] {
        switch step {
        case .stay(let v): return ways(.to(v == "sleep" && light > 0.55 ? "nap" : v), thing) // 亮的时候捂脸睡，暗的时候摊开
        case .to(let aim): return life.ways(for: aim).map { Means($0.kind, $0.sec, effort: $0.effort, leap: life.hugs($0.kind)) }
        case .pounce: if thing.low { return ways(.to("pounce"), thing) }; let all = ways(.reach(nil), thing), up = all.filter(\.leap); return up.isEmpty ? all : up // 扑：贴地的扑过去，举着的蹿起来，不用蹿的就伸爪
        case .reach(let mouth): let on = life.onAt(life.now), up = thing.h - (world.surfaces.first { $0.id == on }?.y ?? 0); return life.ways(mouth, up).map { Means($0.kind, $0.sec, leap: life.hugs($0.kind)) }
        default: return [] } }
    /// 走到地面上一点
    private func walk(_ q: Spot?, hurry: Double = 0) -> String? {
        guard let q else { why = "背后没有空隙"; return nil }; let i = Intent(name(), "walk"); aim = (i.id, q); i.x = (abs(q.x - x) < 60 ? q.x + 90 : q.x) / 1000; i.depth = q.z; i.manner = .init(v: 1, hurry: hurry, dare: 1, fail: false); if hurry > 0.6 { i.pace = "快走" }; return submit(i) ? i.id : nil }
    /// 在它旁边的地上，你一眼看得出是在说它
    private func beside(_ o: Thing) -> Bool { onFloor && max(0, abs(x - (o.x ?? .infinity)) - o.w) < 250 } // 量到它的边，左边右边一样算
    /// 说走到了，得真在那儿
    private func there(_ q: Spot) -> Bool { hypot(x - q.x, z - q.z) < 160 }
    /// 在家具后面，要弄的东西在外头：先绕出来，再做
    private func out(_ step: PixCore.Step, _ thing: Thing, _ manner: Manner) -> String? {
        let w = world.route(Spot(x: x, z: z), Spot(x: thing.x ?? x, z: 0)) ?? [], id = walk(Spot(x: w.last?.x ?? x + 200 * dir, z: -100), hurry: manner.hurry); if let id { then = (id, step, thing, manner) }; return id } // 出来就行，剩下的由要做的事自己走过去
    private var want: Need?
    public func show(_ need: Need?, hurry: Double, light: Double) { want = need;
        self.light = light; var side = 0.0; if let e = ear, life.now < e.until { side = (e.x < x ? -1 : 1) * dir }
        life.affect(face(need, hurry: hurry, kind, light: light, asleep: asleep, side: side)) }
    public func meow() { n += 1; let i = Intent("cry\(n)", "meow"); i.bursts = [[0, CRY[Int(luck(4) * Double(CRY.count))], 1]]; life.submit(i) }
    public func express(_ kind: String) { n += 1; if life.submit(Intent("feel\(n)", kind)).status != .rejected { played?(kind) } }
    /// 每做一个动作报一声名字，点数用
    public var played: ((String) -> Void)?
    public func touched(_ side: Double) { life.poke(side, 0.4) }
    public func listen(_ x: Double) { ear = (x, life.now + 1.4) }
    public func look(_ id: String?) { life.attend(id, 0.8) }

    /// 东西此刻的样子，整个告诉身体。正往下掉的，连掉到哪一层也告诉他：手嘴照落点去，不冲着半空
    public func know(_ o: Thing) { if !o.here { life.setObject(o.id, nil) } else if let x = o.x { life.setObject(o.id, PixBody.Thing(x: x, z: o.z, h: o.h, top: o.top == 0 ? nil : o.top, r: o.r == 0 ? nil : o.r, at: o.at, on: o.on, kind: (o as? Moth).map { $0.night ? "firefly" : "butterfly" }, vx: o.loose || o.flies ? o.vx : nil, land: o.loose && !o.held && !o.gone && o.on == nil ? (world.surfaces.filter { o.x! > $0.x0 && o.x! < $0.x1 && abs(o.z - $0.z) < $0.d && o.h - o.r >= $0.y - 1 }.map(\.y).max() ?? 0) + o.r : nil, nook: o.nook)) } }
    /// 调试面板直接下命令时：手上接着做的都不算了；每件事的结果也给它一份
    public func refresh() { then = nil; alias = nil; aim = nil; led = nil; kind = nil }
    public var told: (([Report]) -> Void)?
    public var pose: Pose { life.pose }
    private var paws: [(x: Double, up: Bool)] = [], trod = 0.0
    /// 爪子落地：身子跑多快就多响，走路轻得听不见。前后脚挨着落算一下
    private func tread(_ world: World, _ me: Cat, _ dt: Double) {
        let p = pose, now = p.legs.map { (x: $0.W.x, up: $0.W.z - p.v[.fl] > 70) }; defer { paws = now }; let v = abs(p.v[.x] - (stood ?? p.v[.x])) / max(dt, 1e-3); stood = p.v[.x]
        guard dt > 0, paws.count == now.count, life.airborne <= 0, life.now > trod + 0.09, zip(paws, now).contains(where: { $0.up && !$1.up }) else { return }
        trod = life.now; let on = life.onAt(life.now); world.sound(me, 0.5 * pow(min(v, 1200) / 1200, 2), "hit", on: world.surfaces.first { $0.id == on }?.thing) }
    private var stood: Double?
    /// 一件事的结果
    private struct Done { var id: String, ok: Bool, why = "" }
    /// me 是谁的身体。碰到东西直接告诉世界，返回动作进行到哪
    public func step(_ dt: Double, _ world: World, _ me: Cat) -> [Report] {
        let L = life, had = Array(L.objects.keys)
        for o in world.things where o !== me { know(o) }
        for id in had where world.get(id) == nil { L.setObject(id, nil) }
        L.tick(L.now + dt)
        for c in L.contacts { let i = L.doing, k = i?.objectId == c.entity || L.toy == c.entity ? 1 : 0.3 // 路过蹭到的，不算使劲踢
            if L.hugs(kind ?? ""), let o = world.get(c.entity), o.yours { let c0 = L.chest; snatch = (o, o.x! - c0[0], o.h - c0[1]) }
            else { world.touch(me, c.part == "LF" || c.part == "RF" ? .paw : Part(rawValue: c.part)!, c.entity, How(push: (c.impulse[0] * k, c.impulse[2] * k))) } }
        if let q = snatch { // 抱住了就从你手里抢走，抱着一起落地才松开
            let c0 = L.chest; if world.get(q.o.id) === q.o { world.touch(me, .grip, q.o.id, How(x: c0[0] + q.x, h: max(q.o.r, c0[1] + q.h))) }
            if L.airborne <= 0 { world.touch(me, .release, q.o.id); snatch = nil } }
        let w = L.task, toy = w?.carry == nil ? nil : L.toy.flatMap { world.get($0) } // 抱着玩具：和手指拿东西走同一个入口
        if let toy {
            if hug !== w { hug = w; grip = Grip() }
            if let r = L.paws(L.now, toy.x!, toy.h - toy.r, grip, 1e-6), r.kind == .carry, !r.free { has = toy.id; world.touch(me, .grip, toy.id, How(x: r.x, h: max(toy.r, r.y + toy.r))) } } // 要这一刻的位置，不是下一帧的
        if let id = has, !(toy != nil && L.now < w!.open ?? w!.carry!.1) { world.touch(me, .release, id, How(vx: toy != nil ? w!.launch : 0)); has = nil }
        if L.flat { let on = L.onAt(L.now); for o in world.things where o.walls > 0 && abs(o.x! - x) < o.w && on == "floor" { world.mark(o, lie: dt) }; for o in world.things where o.loose && !o.held && !o.gone && (o.on ?? "floor") == on && abs(o.x! - x) < 150 && abs(o.vx) < 150 { world.touch(me, .belly, o.id, How(push: (o.x! < x ? -240 : 240, 0))) } } // 肚子贴着地就占地方，压到的东西被挤开
        for s in L.sounds where s.start { world.sound(me, max(0.3, s.loud), s.kind == "meow" && want != .food ? "trill" : s.kind, long: s.b - s.a) } // 那几声录音是他要吃的叫法，别的时候只短短咕噜一声
        let top = L.height, v = dt != 0 ? (top - (h ?? top)) / dt : 0; if vh < -300 && v > vh / 2 { let on = L.onAt(L.now); world.sound(me, -vh / 3000, "hit", on: world.surfaces.first { $0.id == on }?.thing) }; h = top; vh = v // 跳下来落地
        tread(world, me, dt)
        if kind == "pet" || kind == "nudge1" || kind == "knead" { cozy = L.now + 2.5 }; if L.now < cozy && L.now >= purrAt { world.sound(me, 0.5, "purr"); purrAt = L.now + 1.15 } // 摸舒服了打呼噜，一口气一声，手拿开还响一会儿
        var out = L.drain().compactMap { e -> Done? in switch e.status { case .completed: return Done(id: e.id, ok: true); case .cancelled, .rejected: return Done(id: e.id, ok: false, why: e.reason ?? ""); default: return nil } }
        func fail(_ id: String, _ why: String) { for k in out.indices where out[k].id == id && out[k].ok { out[k].ok = false; out[k].why = why } }
        if kind == "leadOn", let g = led, !beside(g.thing) { fail(g.id, "没领到") }; if let g = aim, !there(g.to) { fail(g.id, "没走到") }
        if let q = then, let k = out.firstIndex(where: { $0.id == q.id }) { then = nil; if out[k].ok { out.remove(at: k); if let id = perform(q.step, q.thing, q.manner) { alias = (id, q.id) } else { out.append(Done(id: q.id, ok: false, why: why)) } } }
        if let a = alias { for k in out.indices where out[k].id == a.new { out[k].id = a.old } }
        if let id = already { out.append(Done(id: id, ok: true)); already = nil }
        if toy != nil && grip.ok == false && miss !== w { miss = w; if let i = L.doing { out.append(Done(id: i.id, ok: false, why: "没抓着")) } }
        let all = out.map { Report(id: $0.id, done: $0.ok, why: $0.why) }; told?(all); return all }
}
