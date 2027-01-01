// 自由活动：随时接收意图。可打断的时候立刻从当前姿势和速度接过去；锁定时只缓存最新一个，到过渡点立刻执行
// submit 随时可调；tick(t) 用单调秒推进；两者都把新反馈放进 drain()。不含任何决策。注意、情态、反射、怎么开始和回报在 Body.swift，路怎么走在 Way.swift
import Foundation
private let KEEP = 2.5 // 缓存的意图最多留几秒

/// 房间里的一样东西，由外部给。h 中心离地多高，top 沿口多高，r 半径，at 该站在哪，on 在哪个面上，stop 球将停在哪，cues 要对上的时刻；nook 钻得进去，下面那几个是它多大：half 半宽，back、zb、zf 前后壁，H 沿高
public struct Thing {
    public var x: Double, z: Double?, h: Double?, top: Double?, r: Double?, at: Double?, on: String?, kind: String?, vx: Double?, land: Double?, stop: Double?, reach: Double?, end: Double?
    public var nook = false, half = 455.0, back = 425.0, zb = -190.0, zf = 300.0, H = 165.0
    var cues = Cues(), v: Double?, seen = 0.0 // v 滚得多快：东西自己带着速度就用它的，没给才自己量
    public init(x: Double, z: Double? = nil, h: Double? = nil, top: Double? = nil, r: Double? = nil, at: Double? = nil, on: String? = nil, kind: String? = nil, vx: Double? = nil, land: Double? = nil, nook: Bool = false) { self.land = land; self.x = x; self.z = z; self.h = h; self.top = top; self.r = r; self.at = at; self.on = on; self.kind = kind; self.vx = vx; self.nook = nook }
    func den(_ id: String) -> Nook { Nook(id: id, x: x, half: half, back: back, zb: zb, zf: zf, H: H) }
    /// 画在屏幕哪里
    var spot: P2 { P2(x, G + K * (z ?? 26) - (h ?? 40)) }
}
/// 想做什么。kind 查 ACTIONS；目标一律可以带上，用不用、怎么用看那一行的 target
public final class Intent {
    /// 方式：k 强弱，v 快慢，hesitate 犹豫，hurry 多急，dare 对自己本事的估计（都是 0～1 上下），goal 上去以后要去哪，fail 上高台这回失手
    public struct Manner { public var k: Double?, v: Double?, hesitate: Double?, hurry: Double?, dare: Double?, goal: Double?, fail: Bool; public init(k: Double? = nil, v: Double? = nil, hesitate: Double? = nil, hurry: Double? = nil, dare: Double? = nil, goal: Double? = nil, fail: Bool = false) { self.k = k; self.v = v; self.hesitate = hesitate; self.hurry = hurry; self.dare = dare; self.goal = goal; self.fail = fail } }
    /// 疯跑的一段：上哪个面，或者跑到 x，或者冲到 wall 蹬一脚
    public struct Leg { public var on: String?, x: Double?, wall: Double?; public init(on: String? = nil, x: Double? = nil, wall: Double? = nil) { self.on = on; self.x = x; self.wall = wall }; var spot: Double? { x ?? wall } }
    public let id: String; public internal(set) var kind: String
    /// x 以画面两头为 0 和 1，可以走出画面；depth 走着去时停在多靠里
    public var objectId: String?, x: Double?, on: String?, manner: Manner?, route: [Leg] = [], bursts: [[Double]]?, depth: Double?
    public var bx: Double?, side: Double?, toward: String?, h: Double?, hold: Double?, times: Double?, style: String?, pace: String?, expiresAt: Double?, z: Double?, face: Double?, far: Double?, away: Double?
    var back: Double?, to: Double?, toy: String?, tries = 0, turns = 0 // 身体自己记的：走到画面外从哪走、到哪，玩的是哪一样，走近过几回
    public init(_ id: String, _ kind: String, objectId: String? = nil) { self.id = id; self.kind = kind; self.objectId = objectId }
}
/// 正在做的事。again 走完再看一眼，接着做原来的；to 正往哪个面去；fell 失手了；rep 是表里 run 的那些行；on 下一段；a 真正开始的时刻，v 快慢；bound 冲着去时它在哪
struct Doing { var i: Intent, end: Double, name: String? = nil, note: String? = nil, goal: Double? = nil, dens: [Double] = [], cross = false, again = false, to: String? = nil, fell = false, rep = false, on: More? = nil, a = 0.0, v = 1.0, bound: Double? = nil, high: Double? = nil } // high 起手时目标多高
/// 这回怎么做：k 强弱，v 快慢，h 犹豫，hurry 多急，fail 失手，given 外面说了强弱快慢
struct Tempo { var k = 1.0, v = 1.0, h = 0.0, hurry = 0.0, fail = false, given = false }
/// 应一声：正演着哪一下，说过开始没有
private struct Ack { var i: Intent, c: Call, on = false, done = false }
/// 叠在手头的事上面做的，到 b 结束
struct Layer { var id: String, b: Double }
/// 回执
public struct Receipt { public enum Status { case accepted, deferred, started, completed, cancelled, rejected }
    public var id: String, status: Status, at: Double, reason: String? }
public struct Contact { public var entity: String, part: String, impulse: P3 }
public struct Sound { public var kind: String, loud: Double, a: Double, b: Double, start: Bool }

public final class Life {
    /// 房间归身体记：surfaces 能站的面，第一个是地板；objects 东西在哪（order 是来的先后）；space 他的中心最远能到哪，可以远大于画面；X0、X1 是意图里 x=0 和 x=1 对应的世界位置
    public internal(set) var surfaces = [FLOOR], objects: [String: Thing] = [:]; var order: [String] = []
    public var space: P2; let X0: Double, X1: Double
    public let plan: Plan; public internal(set) var now = 0.0
    /// 此刻的样子，一个时刻只求一次：碰东西、听脚步、画出来用的是同一个
    public var pose: Pose { if let q = posed, q.t == now { return q }; let q = plan.pose(now); posed = q; return q }
    private var posed: Pose?
    var cur: Doing?, next: Intent?, startAt = 0.0, nextBy = 0.0, was: Doing?, quiet = false
    private var acks: [Ack] = [], out: [Receipt] = [], ids: Set<String> = [], ages: [String] = []
    var layers: [Layer] = [], misses: [Double] = [] // misses 扑空、没抓着的时刻
    /// 几点起可以做闲着的小动作，无穷大是不要
    public var idleAt = 0.0
    var kept = 0.0, cutT = -9.0, turned = 0.0, how = Tempo(), dare: Double?, ends = false, pre = 0.0, pawUp = false
    /// 手头这一段和球的约定；toy 玩的是哪一样，ballId 没说时玩哪一样
    public internal(set) var task: Hold?, toy: String?; public var ballId: String?; var hand: String?
    /// 这一步里碰到的、发出的声音
    public internal(set) var contacts: [Contact] = [], sounds: [Sound] = []
    private var touched: [String: [(a: P3, hit: Bool)?]] = [:]
    /// 地面上从一点到另一点中间要拐的点，由外面算；depth 这一趟停在多靠里
    public var turns: ((P2, P2) -> [P2])? { didSet { plan.extra.bend = turns == nil ? nil : { [unowned self] in self.bend($0) } } }
    var depth: Double?
    // 闲着时的小动静各记各的：到几点，随机数，轮到哪一种
    var fidAt: Double?, fidR = 0, fidS = 0.0, stAt: Double?, stR = 0, setAt: Double?, setR = 0, setS = 0.0, varI: Int?, nestAt: Double?, backAt: Double?, pokeT = -9.0
    /// 只是为了走动先站起来
    static let upright: Action = { var a = Action(); a.need = ["stand"]; return a }()
    var attn: (target: String, w: Double, glance: Double)?

    /// 站在 x、醒着开场。nook 是开场就在的那件钻得进去的东西
    public init(x: Double, nook: (id: String, x: Double)? = nil, space: P2 = P2(500, 1e6), seed: Int32, view: P2 = P2(500, 1200), right: Bool = false) {
        self.space = space; X0 = view[0]; X1 = view[1]; plan = Plan(x: x, right: right, seed: seed).wake()
        if let n = nook { objects[n.id] = Thing(x: n.x, nook: true); order = [n.id] }
        now = plan.t + 0.1; kept = now; if plan.goal == nil { plan.goalNow() }; fence() }
    func toWorld(_ x: Double) -> Double { lerp(X0, X1, x) }
    func toUnit(_ X: Double) -> Double { (X - X0) / (X1 - X0) }
    func thing(_ id: String?) -> Thing? { id.flatMap { objects[$0] } }
    private func put(_ id: String, _ o: Thing?) { if o == nil { order.removeAll { $0 == id }; touched[id] = nil } else if objects[id] == nil { order.append(id) }; objects[id] = o }
    /// 物体的位置由外部给出，可以每帧都给；nil 表示它已经不在房间里（要先在画面外）。返回 false 表示现在不能动它，位置保持不变
    @discardableResult public func setObject(_ id: String, _ o: Thing?) -> Bool {
        let p = plan, t = now, l = p.lockAt(t), w = objects[id]; if let o, !o.x.isFinite { return false }
        if w?.nook != true && o?.nook != true {
            guard var o else { put(id, nil); return true }
            if let w { let dt = t - w.seen; o.v = dt > 0 ? (o.x - w.x) / dt : w.v }; if let vx = o.vx { o.v = vx } // 被人挪一下不算滚
            o.seen = t; put(id, o); return true }
        if inBoxAt(t) || l?.why == "airborne" { return o != nil && w != nil && o!.x == w!.x } // 猫在里面，或者正跳向它
        let x = p.at(.x, t); if let o, abs(x - o.x) < o.half + 215 { return false } // 会撞到猫
        if let o, let w, (x < w.x) != (x < o.x) { return false } // 不能从猫身上穿过去
        put(id, o); return true }
    /// 鼻子、前爪碰到物体。dt 离上一次多久，量撞得多快用
    private func touch(_ t: Double, _ dt: Double) {
        let mine = cur.flatMap { c in c.name.flatMap { ACTIONS[$0] }?.tells == true ? c.i.objectId : nil }, eyed = cur.flatMap { c in c.i.objectId ?? (c.name.flatMap { ACTIONS[$0] }.map { $0.needs == "ball" || $0.ball } == true ? c.i.toy : nil) }, q = pose, sd: Double = cos(q.v.yawC) > 0 ? 1 : -1, y = q.v.fl, L = q.legs[0].foot, R = q.legs[1].foot // 一个时刻的姿势只算一次
        let parts = [("nose", P3(q.head[0] + sd * (40 + q.v.hdx), q.head[1] + 40, y + q.head[2] + q.v.hdy - 60)), ("LF", P3(L.x, L.z, y + L.h + 35)), ("RF", P3(R.x, R.z, y + R.h + 35))]
        for id in order { let o = objects[id]!; if o.nook { continue }; let r = o.r ?? 46, z = o.z ?? 60, h = o.h ?? r; var on = touched[id] ?? [nil, nil, nil]
            for (n, (part, a)) in parts.enumerated() {
                let hit = hypot(a[0] - o.x, (a[1] - z) * 0.6, a[2] - h) < r + 40 && !(id == eyed && n > 0 && q.legs[n - 1].foot.free == 0) /* 冲着它来的：走路的脚绕开它，伸出去的爪子才算碰 */, was = on[n]
                if hit && was?.hit != true && id != mine { // 冲着它做的，什么时候碰到由动作自己报；位置照记，不然换面之后拿旧位置算出假的一撞
                    let v = was.map { (a - $0.a) / dt } ?? P3(0, 0, 0); contacts.append(Contact(entity: id, part: part, impulse: P3(jsRound(v[0]), jsRound(v[1]), jsRound(v[2])))) }
                on[n] = (a, hit) }
            touched[id] = on } }
    private func layout() -> [Double] { dens(0).map { jsRound($0.o.x / 25) } }
    /// 正要去的东西挪了位置：从现在的姿势重新规划
    private func follow(_ t: Double) {
        let p = plan; guard let c = cur, let to = c.goal, c.to == nil, next == nil, t - cutT >= 0.35, p.lockAt(t) == nil, !inBoxAt(t) else { return }
        let g = goalOf(c.i), x = p.at(.x, t), r = range(x), cut = layout() != c.dens && (c.cross || (to > x ? r[1] < to - 5 : r[0] > to + 5))
        guard let g else { say(c.i, .cancelled, t, "object-gone"); cur = nil; quiet = true; next = Intent(c.i.id, "observe"); start(t); quiet = false; cur = nil; return }
        if (c.i.objectId != nil || ACTIONS[c.i.kind]!.route == "nook") && abs(g - to) > 25 && c.i.turns < 6 /* 老在晃的不一直追，走到上回看见它的地方就停 */ || cut { c.i.turns += 1; next = c.i; nextBy = t + 1; quiet = true; cur = nil; start(t); quiet = false } }
    /// 能站的面由外部给，地板不用给。他正踩着、正跳向的那个不能动：返回 false，什么也不改
    @discardableResult public func setSurfaces(_ list: [Deck]) -> Bool {
        let p = plan, all = [surfaces[0]] + list.filter { !$0.id.isEmpty && $0.id != surfaces[0].id && $0.x0.isFinite && $0.x1.isFinite && $0.y.isFinite && $0.x1 > $0.x0 && $0.y > 0 }
        for d in [p.deck, p.placeAt(now).deck] where all.first(where: { $0.id == d.id }) != d { return false }
        surfaces = all; p.planes = all; return true }
    /// 这个意图要在哪个面上做：说了 on 就去那；要走动、要碰东西的在东西那个面，没说就是地板；其余就在原地
    func deckOf(_ i: Intent) -> String {
        let here = onAt(now), a = ACTIONS[i.kind]!, floor = surfaces[0].id, o = thing(a.needs == "ball" ? toyOf(i) : i.objectId); if a.edge != nil { return here } // on 说的是要搭的沿，人不上去
        if let on = i.on { return on }
        if a.leaps, let o, (o.on ?? floor) != here, perch(o.stop ?? o.x, o.on ?? floor) != nil { return here }
        let goes = a.route == "always" || a.route == "nook" || a.inNook != nil || a.ground, near = a.route == "maybe" || a.near != nil || a.needs == "ball"
        return goes || near && (i.objectId != nil || i.x != nil || i.bx != nil || a.needs != nil) ? o?.on ?? floor : here }
    /// 先过去：站起来，一跳一跳到那个面，然后接着做原来的意图
    private func climbTo(_ i: Intent, _ T: Double, _ id: String) {
        let p = plan, R = ACTIONS[i.kind]!, at = aimX(i), moving = stand(i, T); cutT = T; say(i, .started, T); _ = p.enter(T, Life.upright, moving: moving, go: true)
        dare = i.manner?.dare; ends = how.fail // 要失手，就得从两头扒沿
        let D = at.map { $0 - p.at(.x, T) } ?? 0, s = sign(D); var goal = i.manner?.goal
        if goal == nil, let at { goal = at - s * (R.leaps ? D * s < 400 ? -400 : min(D * s, R.spot!) : or(or(R.near, R.spot ?? 0), 0)) } // 就在跟前底下，没有扑的距离：从它头上跳过去，落地再回身扑
        let hops = way(id, nil, goal, s); ends = false
        guard let hops else { p.settled(); quiet = false; say(i, .cancelled, T, "unreachable"); return }
        if !moving && urge() != 0 && p.at(.sit, T) > 0.5 { p.t -= 0.35 } // 急：站到一大半就开始拧身、起跑
        let fell = climb(hops, h: how.h, pace: i.pace, fail: how.fail); if !fell { p.t -= 0.35 * urge() } // 急着的：落地沉下去那一下就接着做，不等站直
        cur = Doing(i: i, end: p.t, name: i.kind, again: !fell, to: id, fell: fell) }
    /// 这个意图要走到哪里（世界坐标）；目标物体不在了返回 nil
    func goalOf(_ i: Intent) -> Double? {
        let p = plan, x = p.at(.x, now); if ACTIONS[i.kind]!.route == "nook" { return den(i).map { $0.x - (x < $0.x ? 1 : -1) * ($0.half + 365) } }
        guard i.objectId != nil else { return i.x.map { clamp(toWorld($0), space[0], space[1]) } }
        guard let o = thing(i.objectId) else { return nil }; let s: Double = x < o.x ? 1 : -1; if o.nook { return o.x - s * (o.half + 365) }
        let d = abs(o.x - x), R = o.reach ?? 330; if d > R * 0.55 && d < R + 50 && cos(p.at(.yawC, now)) * s > 0.7 { return x } // 已经够得着就不退回去
        return clamp(o.x - s * R, space[0], space[1]) } // 停在鼻子够得着的地方
    @discardableResult func say(_ i: Intent, _ status: Receipt.Status, _ at: Double, _ reason: String? = nil) -> Receipt { tell(i.id, status, at, reason) }
    @discardableResult func tell(_ id: String, _ status: Receipt.Status, _ at: Double, _ reason: String? = nil) -> Receipt { let m = Receipt(id: id, status: status, at: at, reason: reason); if !quiet { out.append(m) }; return m }
    public func drain() -> [Receipt] { let o = out; out = []; return o }
    public var asleep: Bool { plan.asleepAt(now) }
    public var busy: Bool { cur != nil || next != nil }
    /// 没在回应谁、没有叠着的小动作
    var alone: Bool { acks.isEmpty && layers.isEmpty }
    var answering: Bool { !acks.isEmpty }
    /// 记下编号，太久的忘掉
    func admit(_ id: String) { ids.insert(id); ages.append(id); if ages.count > 4000 { ids.remove(ages.removeFirst()) } }

    @discardableResult public func submit(_ i: Intent) -> Receipt {
        let t = now, p = plan; func no(_ r: String) -> Receipt { say(i, .rejected, t, r) }
        if i.id.isEmpty { return no("invalid-id") }; if ids.contains(i.id) { return no("duplicate-id") }
        let row0 = ACTIONS[i.kind], use = row0?.target
        if use == "place" && i.objectId != nil && i.x == nil { guard let o = thing(i.objectId) else { return no("unsupported-object") }; i.x = toUnit(o.at ?? o.x) }
        if use != "object" && !(row0?.route == "nook" && thing(i.objectId)?.nook == true) { i.objectId = nil }
        let was = toy; toy = toyOf(i); let alt = pick(i); toy = was; if let alt { return alt }; let row = ACTIONS[i.kind]!
        if let e = i.expiresAt, !(e > t) { return no("expired") }
        if let x = i.x { if !(x.isFinite && toWorld(x) >= space[0] - 1 && toWorld(x) <= space[1] + 1) { return no("invalid-x") } } else if row.route == "always" { return no("invalid-x") }
        if (i.objectId != nil ? thing(i.objectId) == nil : row.tells) || row.route == "nook" && den(i) == nil { return no("unsupported-object") }
        if row.need != nil && row.roomy && p.nook != nil { return no("no-room") }
        let id = deckOf(i); if !surfaces.contains(where: { $0.id == id }) { return no("unknown-surface") }; if id != p.deck.id && way(id) == nil { return no("unreachable") }
        admit(i.id)
        if row.calls { let c = p.call(t, row.call ?? i.style), r = say(i, .accepted, t, c.merged != 0 ? "merged" : nil); acks.append(Ack(i: i, c: c)); return r } // look 看人 / glance 瞥一眼 / ear 装没听见 / snooze、stir 睡着只动耳 / drowsy 困倦睁眼
        if let next { say(next, .cancelled, t, "superseded") }
        let r = say(i, .accepted, t); next = i; startAt = p.safeTime(t, row.need != nil && !row.need!.contains("stand"))
        while row.flow && row.run != nil && FEET.allSatisfy({ !p.foot($0, startAt).lock && p.lastStep($0).dangle == nil }) { startAt += 1.0 / 60 } // 当场就起跳的：四脚都悬着没处蹬，等第一只脚沾地；被提着的不会自己落地，不等
        nextBy = t + KEEP; p.notice(t, i.x.map { toWorld($0) } ?? thing(i.objectId)?.x)
        if startAt > t + 1e-9 { say(i, .deferred, t, p.lockAt(t)?.why ?? "airborne") } else { start(t) }
        return r }
    public func tick(_ t: Double) { let was = now; contacts = []; advance(t); after(was); if t > was && !order.isEmpty { touch(t, max(t - was, 1e-3)) } } // 都安排好了才看碰没碰到：和画出来的是同一个姿势
    private func advance(_ t: Double) {
        if !(t > now) { return } // 时间不倒流
        while true { // 按先后处理，间隔很久才 tick 一次也不会漏
            let a = next != nil ? startAt : .infinity, b = cur != nil && !(next != nil && cur!.again) ? cur!.end : .infinity; if min(a, b) > t { break } // 有新命令等着，就不再接着做旧的
            if b <= a { now = max(now, b); let c = cur!; cur = nil; if (c.on != nil || c.again) && chain(c, b) { continue }
                let dud = c.fell || void(c) || c.rep && emptied(c, b); say(c.i, dud ? .cancelled : .completed, b, dud ? "miss" : c.note); if idleAt != 0 { idleAt = b + 0.4 + plan.rnd() * 0.8 }
            } else { now = max(now, a); start(a) } }
        let p = plan; now = t; follow(t); aimEye(); p.drive(t, cur?.rep)
        if !acks.isEmpty {
            for k in acks.indices { let q = acks[k]; if !q.on && t >= q.c.a { acks[k].on = true; say(q.i, .started, q.c.a) }; if acks[k].on && t >= q.c.e + 0.7 { acks[k].done = true; say(q.i, .completed, q.c.e + 0.7) } }
            acks.removeAll { $0.done } }
        if !busy && t > p.t && t > idleAt && !asleep && alone && !((attn?.w ?? 0) > 0.15) { // 闲着：看看远处、瞥一眼别处、转只耳朵，或只眨眼
            let up = p.down01(t) < 0.01; var d = 0.0
            if idleAt != 0 { let r = p.rnd(), a = t + 0.02
                if r < 0.34 { let y: Double = p.rnd() < 0.5 ? -5 : 4; d = 1 + p.rnd() * 1.3; p.glance(a, p.dir * 11, y, d) } // 正脸看镜头只留给“看你”
                else if r < 0.5 { p.ignore(a, .ear, 0.9) }
                else if up { p.blinkAt(a); if r < 0.8 { let x: Double = p.rnd() < 0.5 ? -10 : 10, y: Double = p.rnd() < 0.5 ? -4 : 5; d = 0.6 + p.rnd() * 0.8; p.glance(a + 0.08, x, y, d) } else { p.twitch(a + 0.5, floor(p.rnd() * 3), 0.7) } } }
            idleAt = t + d + 1.4 + p.rnd() * 2.4 }
        linger(t); fidget(t); settle(t)
        if t - kept > 30 { kept = t; p.compact(t - 10) } }
    func start(_ T: Double) {
        let i = next!, p = plan, keep = p.pace; how = tempo(i); p.pace = clamp(p.pace * (how.given ? how.v : 1) * (1 - 0.25 * how.h), 0.55, 1.4)
        fence(p.at(.x, T), p.placeAt(T).deck); depth = i.depth; i.depth = nil; startOne(T); depth = nil; after0(T, i, keep) }
    private func startOne(_ T: Double) {
        let i = next!, p = plan; next = nil; was = nil; task = nil // 换别的事做，嘴里、怀里的就松开
        if i.expiresAt.map({ $0 <= T }) == true || T > nextBy { say(i, .cancelled, T, "expired"); return } // 原动作照旧走完
        if let c = cur { say(c.i, .cancelled, T, "superseded"); was = c; cur = nil }
        let id = deckOf(i); if id != onAt(T) { climbTo(i, T, id); return }
        if startRep(i, T) { return }
        let moving = stand(i, T), row = ACTIONS[i.kind]!; cutT = T; say(i, .started, T)
        if row.path != nil || row.legs {
            _ = p.enter(T, row, moving: moving, go: false); fence(); if !row.legs && !row.away && i.x != nil { cross(aimX(i)!) }; let a = p.t
            if row.legs { romp(i.route) } else { p.t = a + row.path!(p, p.tr, a, errand(i)) }
            p.st(row.name, a, p.t); cur = Doing(i: i, end: p.t); return }
        let toNook = row.route == "nook", den = den(i), box = !toNook && den != nil && den!.id == i.objectId, go = row.route == "always" || row.route == "maybe" && (i.objectId != nil || i.x != nil) || toNook && p.nook == nil
        var X = go ? goalOf(i)! : 0, crossed = p.nook != nil; let goal = go ? X : nil, dens = layout(), e = p.enter(T, row, moving: moving, go: go); var note = go ? nil : e.note
        if p.nook != nil && (go || toNook) { let b = den!; leave(go && !box ? (X > b.x ? 1 : -1) : b.x - b.half - 365 >= space[0] ? -1 : 1); if toNook { cur = Doing(i: i, end: p.t); return } }
        if go && !box && !toNook && cross(X) { crossed = true }
        fence(); if go && !box && !toNook { X = clamp(X, p.room[0], p.room[1]) }
        if go {
            let d = X - p.tr.x.end
            if box || toNook { let b = den!; if moving || abs(d) > 6 || p.dir != (X < b.x ? 1 : -1) { toBox(b, toNook, i.bx) } else if toNook { jumpIn(b, i.bx) }; if !toNook { row.atNook!(p) } }
            else if !moving && abs(d) < 40 { if let play = row.play { play["stand"]!(p) } else { note = "already-there" } }
            else { let z = lerp(-80, 40, p.rnd()), face = i.objectId == nil ? nil : or(sign(thing(i.objectId)!.x - X), 1)
                if hie(X, z, face, i.pace) { if let end = row.end { p.pause(end) } } else { var g = Ask(), o = Ask(); g.x = X; g.z = z; g.face = face; o.end = row.end; o.pace = i.pace; p.travel([g], o) } }
        } else if let play = row.play { play[e.pose]!(p) }
        cur = Doing(i: i, end: p.t, note: note, goal: goal, dens: dens, cross: crossed) }
    /// 一路走着做的那些行要知道的
    private func errand(_ i: Intent) -> Ask {
        var o = ask(i); o.at = aimX(i); o.x = i.x; o.style = i.style; o.z = i.z; o.face = i.face; o.far = i.far; o.away = i.away; o.back = i.back; o.to = i.to; o.pace = i.pace
        if let m = i.manner { o.manner = Mod(k: m.k ?? 1, v: m.v ?? 1) }; o.hie = { [unowned self] in self.hie($0, $1) }; return o } // 急就跑过去
}
