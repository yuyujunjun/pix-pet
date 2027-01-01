import Foundation

/// 身体要会的事。大脑只说做什么、对谁、有多急；怎么走、够不够得着、用哪只爪归身体
public protocol Body: AnyObject {
    var x: Double { get }; var up: Double { get } /* 脚下那层离地多高 */; var dir: Double { get }; var asleep: Bool { get }
    /// 抱着哪样东西；上一回为什么做不到
    var has: String? { get }; var why: String { get }
    /// 要达到这一步的目的，此刻有哪些办法
    func ways(_ step: Step, _ thing: Thing) -> [Means]
    /// 开始做就返回编号；做不到返回 nil，手头的不受影响
    func perform(_ step: Step, _ thing: Thing, _ manner: Manner) -> String?
    func step(_ dt: Double, _ world: World, _ me: Cat) -> [Report]
    /// 此刻想要什么、多急，好让耳朵尾巴瞳孔配合
    func show(_ need: Need?, hurry: Double, light: Double)
    func meow(); func listen(_ x: Double); func look(_ id: String?); func touched(_ side: Double)
    /// 心里那一下露在脸上，不耽误手头的事
    func express(_ kind: String)
}
/// v 多快，hurry 多急，dare 胆子多大，fail 这回会高估自己
public struct Manner { public var v = 1.0, hurry = 0.0, dare = 1.0, fail = false; public init(v: Double = 1, hurry: Double = 0, dare: Double = 1, fail: Bool = false) { self.v = v; self.hurry = hurry; self.dare = dare; self.fail = fail } }
/// 一个办法：要几秒，多费劲，跳不跳起来
public struct Means { public let kind: String, sec, effort: Double, leap: Bool; public init(_ kind: String, _ sec: Double, effort: Double = 0, leap: Bool = false) { self.kind = kind; self.sec = sec; self.effort = effort; self.leap = leap } }
public struct Report { public let id: String, done: Bool, why: String; public init(id: String, done: Bool, why: String = "") { self.id = id; self.done = done; self.why = why } }

/// 猫：需求慢慢涨；在他知道的东西里挑一件此刻最想做的；按步骤做，做不到换办法，做腻了换别的
public final class Cat: Thing {
    // 每秒涨多少。负数是平时没有、来了会自己消退的：safe 被吓到了想躲，space 摸烦了别碰我
    static let rise: [Need: Double] = [.food: 1.0 / 5400, .thirst: 1.0 / 3000, .fun: 1.0 / 160, .rest: 1.0 / 3600, .sleep: 1.0 / 700, .clean: 1.0 / 1200, .curious: 1.0 / 400, .love: 1.0 / 800, .safe: -1.0 / 150, .space: -1.0 / 120]
    /// 待着时每秒消多少；手头的事、刚起劲的事要好过它几倍才换；差不到几成算一样想
    static let resting = 1.0 / 300, going = 1.8, alike = 0.7
    // 对你的碰和响动的回应，不靠挑
    static let pet = Way("摸", .love, 4, always: 0.7, gain: 0.2, [.to("petted")]), itch = Way("有点烦", .love, 4, always: 0.7, gain: 0.05, [.to("irked")]), lean = Way("靠过来", .love, 4, always: 0.7, gain: 0.2, [.to("nuzzle")])
    static let enough = Way("烦了", .space, 4, gain: 0.1, ["annoyed", .to("shoo"), "shake"]), scare = Way("吓一跳", .safe, 9, always: 1, ["startle"]), hung = Way("被提着", .space, 9, always: 1, [.to("lifted")]), down = Way("放下来", .curious, 4, always: 0.7, [.to("setDown"), .to("look")]), lost = Way("没吃到", .food, 1, ["sit", "letdown", "lookYou"])
    /// 多久以内的好事算它带来的
    static let soon = 20.0
    /// 他自己做的两件事，也等着看你怎么回：来找你，嫌烦走开
    static let bid = "找你", off = "走开"
    /// 刚来的时候：来找你有没有用，一半一半
    static let born = [bid + ">love": 0.5]
    /// 你给他定的：少来找你、脾气不再变
    public var quiet = false, steady = false
    /// 兴头几天凉掉一大半、有多会忽然迷上什么；脾气几天才跟着挪
    static let fad = 5.0, whim = 0.35, temper = 60.0

    /// 正在做的一件事
    final class Act { let o: Thing, f: Way, k: String, w: Double; var steps: [Step], miss = 0, i = 0, way = 0, id: String?, stay = false, closing: Bool, hush = 0.0, shift = 0.0
        init(_ o: Thing, _ f: Way, _ k: String, _ w: Double, closing: Bool = false) { self.o = o; self.f = f; steps = f.steps; self.k = k; self.w = w; self.closing = closing } }

    public let body: Body, rnd: () -> Double
    public private(set) var need: [Need: Double] = [:], nature: [Need: Double] = [:]
    /// 每件事有多爱做。taste 是脾气，生来各不相同，几周才动一点；craze 是这阵子的兴头，几天就换；bored 是刚做过几回，腻了，几分钟就过去
    public private(set) var taste: [String: Double] = [:], craze: [String: Double] = [:], bored: [String: Double] = [:]; private var drift = 0.0
    var knows: [String: Double] = [:], stir: [String: Double] = [:], saw: [String: (Double, Double)] = [:], did: [String: Double] = [:]
    var act: Act?, last: Need?, was: (k: String, t: Double)?, heard: (thing: Thing, until: Double)?, next = 0.0, t = 0.0, cryAt = 0.0, faceAt = 0.0, mood: (kind: String, at: Double)?, paused = false
    /// 学到的：听见什么、到了几点，之后有哪种好事，各有几成把握。刚听见的先记着，等着看有没有好事。links 一两回就起来，落空就往 roots 掉；roots 是养成的习惯，慢慢才动，所以不会落空一次就全忘
    public private(set) var links = Cat.born, roots = Cat.born; private var recent: [String: Double] = [:], slot = "", fed = false
    /// 每种东西碰过几回；进门时就在的不算新鲜
    private var met: [String: Double] = [:], home = false
    public var log: ((String) -> Void)?

    public init(_ body: Body, _ rnd: @escaping () -> Double) {
        self.body = body; self.rnd = rnd; super.init("cat", "自己", "fur"); itself = true; touch = [.finger: Touch(tire: 0.16), .stroke: Touch(tire: 0.01)] // 戳一下和顺着摸，各自多容易烦
        for n in Need.allCases { need[n] = Self.rise[n]! > 0 ? rnd() * 0.6 : 0; nature[n] = 0.6 + rnd() * 0.8 }
    }
    public override var x: Double? { get { body.x } set {} }
    public override var hasBody: Bool { true }
    public var dir: Double { body.dir }
    /// 此刻在做什么，给人看的
    /// 趴着坐着歇着，只有小动作
    public var resting: Bool { act?.stay ?? false }
    public var doing: (need: Need, name: String, thing: Thing, step: Int)? { act.map { ($0.f.need, $0.f.name, $0.o, $0.i) } }

    /// 离开再回来还是他：性格不变，离开多久需求就涨多久
    public struct Saved: Codable { public var need, nature: [String: Double], taste, bored: [String: Double], links, roots, met, craze: [String: Double]?, quiet, steady: Bool? }
    public func save() -> Saved { func s(_ q: [Need: Double]) -> [String: Double] { Dictionary(uniqueKeysWithValues: q.map { ($0.rawValue, $1) }) }; return Saved(need: s(need), nature: s(nature), taste: taste, bored: bored, links: links, roots: roots, met: met, craze: craze, quiet: quiet, steady: steady) }
    public func load(_ s: Saved, away: Double) {
        for n in Need.allCases { if let v = s.nature[n.rawValue] { nature[n] = v }; let up = n == .rest || n == .sleep ? -Self.resting : Self.rise[n]! /* 你不在时他自己睡过了 */; let v = s.need[n.rawValue] ?? 0, top = n == .love ? 1 : max(v, 0.6) /* 不拿饿着、闷着罚你离开，只会更想你 */; need[n] = max(0, min(top, v + up * away)) }
        links = Self.born.merging(s.links ?? [:]) { $1 }; roots = Self.born.merging(s.roots ?? [:]) { $1 }; quiet = s.quiet ?? false; steady = s.steady ?? false; met = s.met ?? [:]; taste.merge(s.taste) { $1 }; for (k, v) in s.bored { bored[k] = v * exp(-away / 500) }; craze = s.craze ?? [:]; wander(away)
    }
    /// 日子过去了 s 秒：兴头慢慢凉，也会无缘无故迷上别的；一直迷着的，脾气也跟着挪一点
    private func wander(_ s: Double) { if steady { return }
        let days = s / 86400, keep = exp(-days / Self.fad), kick = Self.whim * (1 - keep * keep).squareRoot()
        for k in taste.keys.sorted() where taste[k] != 1 { let old = craze[k] ?? 0; craze[k] = old * keep + kick * (rnd() + rnd() + rnd() - 1.5) * 2; taste[k] = max(0.3, min(1.7, taste[k]! * exp(old * (1 - exp(-days / Self.temper))))) } }

    /// 这一回灵不灵验：眼下的把握跟得快，习惯跟得慢
    private func learn(_ k: String, _ came: Bool) {
        let slow = roots[k] ?? 0, new = came ? 1 - (1 - (links[k] ?? 0)) * 0.75 : slow + ((links[k] ?? 0) - slow) * 0.7, root = slow + (new - slow) * 0.08 - (came ? 0 : slow * 0.1)
        links[k] = new < 0.05 ? nil : new; roots[k] = new < 0.05 ? nil : root }
    /// 有好事了：刚听见的那些、这会儿的钟点，都更有把握
    private func reward(_ n: Need) {
        for (c, s) in recent where t < s + Self.soon { learn(c + ">" + n.rawValue, true); recent[c] = nil }; if n == .food, !fed { fed = true; learn(slot + ">" + n.rawValue, true) } }
    /// 等了一阵什么也没有
    private func fade(_ c: String) { for k in Array(links.keys) where k.hasPrefix(c + ">") { learn(k, false) } }
    /// 听见这个、到了这个点，就惦记起常跟着来的好事；怎么开口，和平时想要时一样自己挑。返回想起来没有
    @discardableResult private func remind(_ c: String) -> Bool {
        var hit = false; for n in [Need.food, .love] { if let k = links[c + ">" + n.rawValue], rnd() < k { need[n] = max(need[n]!, k); hopes[n] = t; hit = true; log?("想起来了 \(c)") } }; return hit }
    private var hopes: [Need: Double] = [:]
    /// 忘掉养成的习惯
    public func forget() { links = Self.born; roots = Self.born; recent = [:] }
    private func remember(_ world: World) {
        for (c, s) in recent where t >= s + Self.soon { recent[c] = nil; fade(c)
            if c == Self.bid { need[.love]! *= 0.3 } // 来找你，没人理：收了，这一阵不再来
            if c == Self.off { need[.space] = 0; need[.love] = min(1, need[.love]! + 0.3) } } // 他要走你就停手：很快又想来
        let now = "钟\(Int(world.hour * 2))"; if now != slot { if !slot.isEmpty && !fed { fade(slot) }; slot = now; fed = false; remind(now) } // 每半小时一格，到点就惦记
        if !home { home = true; for o in world.things where met[o.kind] == nil { met[o.kind] = 99 } } }
    /// 你刚回来：离开越久越想你，就越先来找你
    public func greet() { stir["you"] = t }
    /// 看见的才知道：面前的、在动的、被人拿着的；一直在屋里的家具进门就认识
    private func see(_ world: World) {
        for o in world.things {
            let near = o.x == nil || !o.loose || (o.x! - body.x) * body.dir > -200 || abs(o.vx) > 60
            if near && !body.asleep || o.held { knows[o.id] = t }
            if o.held, o.id != body.has, !body.asleep, let at = saw[o.id], hypot(o.x! - at.0, o.h - at.1) > 1 { stir[o.id] = t }
            saw[o.id] = o.held ? (o.x!, o.h) : nil
        }
        for id in Array(knows.keys) where world.get(id) == nil { knows[id] = nil }
    }
    /// 此刻有多想对 o 做 f
    private func want(_ o: Thing, _ f: Way, _ k: String) -> Double {
        let n = f.need; if need[n]! < f.from && act?.f !== f { return 0 }
        let far = o.x.map { abs($0 - body.x) } ?? 0, fresh = stir[o.id].map { t < $0 + 10 } ?? false || hopes[n].map { t < $0 + Self.soon } ?? false // 刚勾起来的最勾人：听见看见的东西、正盼着的好事
        let prey = f.need == .fun && f.plan != nil && (o.yours || o.flies) || n == .curious && o.fresh /* 刚响过的地方 */; var w = pow(max(need[n]!, f.always, prey ? 0.55 : 0), 1.5) * f.pull * (prey ? 3 : 1) /* 你拿着逗的，不闷也想玩 */ * (fresh ? 4 : 1) * nature[n]!
        if act == nil && n == last { w *= Self.going } // 刚做完一件，兴头还在，下一件多半还是这类
        if f.reaches, body.ways(.reach(nil), o).isEmpty && o.h > body.up { w *= 0.1 * exp(-3 * (bored[k] ?? 0)) } // 明摆着够不着，没多大想头；一放低又来劲了
        if n == .curious && o.loose { w *= 1 + 3 * exp(-(met[o.kind] ?? 0)) } // 没见过的先去认识认识
        if n != .safe { w *= pow(1 - need[.safe]!, 2) } // 怕的时候别的都没心思
        if n == .love { w *= pow(1 - need[.space]!, 2) } // 烦你的时候不撒娇
        if n == .love && o.person { w *= (0.25 + 1.25 * (links[Self.bid + ">love"] ?? 0)) * (quiet ? 0.1 : 1) } // 你常理他，他就常来
        if taste[k] == nil { let flat = n == .food || n == .safe; taste[k] = flat ? 1 /* 吃和怕不分爱不爱 */ : 0.3 + 1.4 * rnd(); if !flat && craze[k] == nil { craze[k] = Self.whim * (rnd() + rnd() + rnd() - 1.5) * 2 } } // 他不是今天才生下来的，头一天就有正迷的
        return w * taste[k]! * exp(craze[k] ?? 0) / (1 + far / 3000) / (1 + (bored[k] ?? 0) + (f.plan == nil ? bored[f.name] ?? 0 : 0))
    }
    private func can(_ o: Thing, _ f: Way) -> Bool { !o.gone && o.here && f.fits(o) && (o.low || f.reaches) }
    /// 调试时停下他自己的主意
    public func hold(_ on: Bool) { paused = on; if on { act = nil } }
    private func choose(_ world: World) {
        if paused { return }
        var all: [Act] = []; for o in world.things where knows[o.id] != nil { for f in Way.all where can(o, f) { let k = o.kind + ":" + f.name; all.append(Act(o, f, k, want(o, f, k))) } }
        guard let best = all.max(by: { $0.w < $1.w }), best.w > 0 else { return } // 一样高取哪个都行，下面还要在差不多的里挑
        let first = all.first { $0.w == best.w }!
        if let a = act {
            if first.w * Self.alike <= want(a.o, a.f, a.k) * Self.going || first.k == a.k { return } // 差不到三成算一样想，不为这个换
            if first.w < 1.5 { if a.closing { return }; if a.stay && a.i + 1 < a.steps.count { return close() } } // 不急的事，等他把收尾做完：睡醒先伸懒腰
        }
        var had = Set<String>(); let top = all.enumerated().filter { $1.w > first.w * Self.alike }.sorted { $0.1.w != $1.1.w ? $0.1.w > $1.1.w : $0.0 < $1.0 }.filter { had.insert($0.1.f.plan == nil ? $0.1.f.name : $0.1.k).inserted } // 同一种做法只算一份，东西多不占便宜
        let q = top[Int(rnd() * Double(top.count))].1
        if let a = act, !a.closing, q.w < 3 { express("rethink", 0.4) } else if stir[q.o.id].map({ t < $0 + 3 }) ?? false { express("spark", 0.6) } else if act == nil && top.count > 3 { express("hesitate", 0.15) }
        begin(q)
    }
    /// 待够了，做后面的收尾
    private func close() { guard let a = act else { return }; a.closing = true; a.i += 1; a.way = 0; go() }
    /// 做完一件事不久就有好吃的、被摸得舒服，以后更爱做它
    private func praise() { if let w = was, t < w.t + 20 { craze[w.k] = min(1, (craze[w.k] ?? 0) + 0.15) }; was = nil }
    private func begin(_ q: Act) { leave(); act = q; last = q.f.need; go() }
    /// 做眼前这一步，一个办法不行换下一个；都不行就算了
    private func go() {
        guard let a = act else { return }
        if a.i >= a.steps.count, !a.closing, let s = a.f.plan?(scene(a)) { a.steps.append(s) }
        guard a.i < a.steps.count else { ease(a.f.need, a.f.gain); if a.f.need == .love && a.o.person && !a.closing { recent[Self.bid] = t }; if a.f === Self.enough { recent[Self.off] = t }; if a.f.gain >= 0.2 { express("pleased", 0.4) }; return end() }
        guard can(a.o, a.f) else { return end() } // 前提没了，做完手上这一步就算了
        while a.way < a.steps[a.i].choices.count { if attempt(a, a.way) { return }; a.way += 1 }
        if a.f.plan != nil { a.miss += 1; a.i += 1; a.way = 0; return go() } // 失手了：看看现在什么情形，再定下一步
        express("letdown", 0.4); end()
    }
    private func scene(_ a: Act) -> Way.Scene { Way.Scene(o: a.o, n: a.i, miss: a.miss, last: a.steps.last, far: abs((a.o.x ?? body.x) - body.x) > 420, can: !body.ways(.reach(nil), a.o).isEmpty, below: a.o.h < body.up, aloft: body.up > 0, up: !a.o.low || a.o.flies, yours: a.o.yours, need: need[a.f.need]!, rnd: rnd) }
    /// 所有动作都从这里挑：越急越挑快的，越困越省力气，有精神才爱蹿，刚用过的少用，剩下的看心血来潮
    private func pick(_ ways: [Means], _ hurry: Double) -> [String] {
        ways.map { q in let fit = pow(q.sec, -2 * hurry) * (1 - need[.sleep]! * q.effort / (1 + q.effort)) * (q.leap ? 2 * (1 - need[.sleep]!) : 1) / (1 + (worn[q.kind] ?? 0)); return (q.kind, -Foundation.log(1 - rnd()) / (fit + 1e-9)) }.sorted { $0.1 < $1.1 }.map { $0.0 }
    }
    /// 做一步。只说了目的的，挑到能做的为止；返回编号
    private func does(_ s: Step, _ o: Thing, _ m: Manner) -> String? {
        switch s {
        case .to, .reach, .pounce, .stay: for q in pick(body.ways(s, o), m.hurry) { if let id = body.perform(s.stays ? .stay(q) : .act(q), o, m) { worn[q, default: 0] += 1; return id } }; return nil
        default: let id = body.perform(s, o, m); if id != nil, case .act(let q) = s { worn[q, default: 0] += 1 }; return id }
    }
    private func attempt(_ a: Act, _ k: Int) -> Bool {
        let s = a.steps[a.i].choices[k], m = Manner(v: 0.8 + 0.5 * min(1, a.w), hurry: min(1, a.w / 3), dare: 1.6 - 1.1 * nature[.safe]! /* 容易受惊的胆子小 */, fail: rnd() < 0.06 /* 偶尔高估自己 */)
        guard let id = does(s, a.o, m) else { if k == 0 && a.way == 0 { log?("做不到 \(a.o.id) \(s)：\(body.why)") }; return false }
        a.id = id; a.way = k; if case .stay = s { a.stay = true } else { a.stay = false }; a.shift = t + (a.f.need == .sleep ? 25 + 50 * rnd() : 10 + 20 * rnd()); return true
    }
    /// 最近用得多勤。大半个钟头才淡掉，睡一觉醒来还记得上回怎么睡的
    private var worn: [String: Double] = [:]
    /// 心里有了这么一下，多半露在脸上；隔一阵才有一回，不挤眉弄眼
    private func express(_ aim: String, _ odds: Double) { if t >= faceAt, !body.asleep, rnd() < odds, let kind = pick(body.ways(.to(aim), self), 0).first { mood = (kind, t + 0.4); faceAt = t + 10 } }
    /// 放下手里的事，做没做完都腻一点
    private func leave() { guard let a = act else { return }; bored[a.k, default: 0] += a.f.tire; bored[a.f.name, default: 0] += a.f.tire; /* 换样东西照旧这么玩，也腻 */ if taste[a.k] != nil && a.f.need != .food { was = (a.k, t) } }
    private func end() { leave(); act = nil }
    private func ease(_ n: Need, _ v: Double) { need[n] = max(0, need[n]! - v) }

    /// 世界告诉他发生了什么，感受由他自己定
    public override func feel(_ q: Fact) {
        if q.who === self { did[q.thing.id] = t; met[q.thing.kind, default: 0] += 1; if q.eaten > 0 { ease(.food, q.eaten); praise(); reward(.food) } else if q.part == .paw && q.thing.toy { ease(.fun, 0.06) }; return }
        if q.part == .grip { return begin(Act(self, Self.hung, "space", 9, closing: true)) }; if q.part == .release { return begin(Act(self, Self.down, "curious", 2, closing: true)) } // 被提起来、被放下
        recent[Self.off] = nil; if q.part == .finger { body.touched(q.how.side ?? 1) }
        need[.space] = min(1, need[.space]! + (touch[q.part]?.tire ?? 0)); let tired = need[.space]!
        if body.asleep && tired < 0.45 { // 睡着被碰：动一动、翻个身接着睡，碰烦了才醒
            if let a = act, a.stay, t > a.hush { a.hush = t + 4; a.id = does(.to("stir"), q.thing, Manner(v: 0.8)) ?? a.id }; return
        }
        if let a = act, !a.closing, tired < 0.45, rnd() < min(0.6, a.w / 3) { faceAt = 0; return express("busy", 1) } // 正忙着，抬眼看你一下接着做
        let f = tired > 0.65 ? Self.enough : tired > 0.45 ? Self.itch : q.part == .stroke ? Self.lean : Self.pet
        if act?.f !== f { begin(Act(q.thing, f, f.need.rawValue, 1, closing: true)) } // 回应你，做完再想别的
        if f === Self.pet || f === Self.lean { praise(); reward(.love) }
    }
    /// 听见响动。眼前正在弄的、刚碰过的东西响了是意料之中；别的就是意外：耳朵转过去，看一眼，也就知道它在哪了
    public override func hear(_ thing: Thing, _ loud: Double, _ now: Double, how: String, on: Thing?, stuff: String?, long: Double?) {
        guard thing !== self, !held, let tx = thing.x else { return }; let near = loud / (1 + abs(tx - body.x) / 2000); if loud < 0.1 || near < 0.08 { return }
        let seen = (tx - body.x) * body.dir > 0 && !body.asleep, just = did[thing.id].map { now < $0 + 4 } ?? false, mine = act?.o === thing || just
        if mine && (seen || just) { return }; if let h = heard, h.thing === thing, h.until > now { return }
        body.listen(tx); knows[thing.id] = now; heard = (thing, now + 1.2 + near); next = 0
        if body.asleep ? near > 0.5 : !thing.toy && near > 0.6 { need[.safe] = min(1, need[.safe]! + near * 0.7); begin(Act(thing, Self.scare, "safe", 3, closing: true)) } // 吓一跳：睡着时近处一响，醒着时不是玩具又特别响
        let cue = thing.kind + "·" + how; if !mine { recent[cue] = t }
        if mine || !remind(cue) { stir[thing.id] = now } // 知道这一声是什么意思，就不用过去查了
        if !mine { let n: Need = thing.toy ? .fun : .curious; need[n] = min(1, need[n]! + (thing.toy ? 0.5 : 0.15) * near) }
        log?("听见 \(thing.name)")
    }
    /// 精神头：清晨傍晚半明半暗时最足，大中午犯困，夜里平常
    static func pep(_ light: Double) -> Double { 1 + 0.8 * exp(-pow((light - 0.45) / 0.15, 2)) - 0.4 * max(0, min(1, (light - 0.7) / 0.15)) }

    public override func live(_ dt: Double, _ world: World) {
        t = world.t; remember(world); see(world); let g = Self.pep(world.light)
        for n in Need.allCases { need[n] = max(0, min(1, need[n]! + Self.rise[n]! * (n == .fun || n == .curious ? g : n == .sleep ? 1 / g : 1) * dt)) }
        for k in Array(bored.keys) { bored[k]! *= exp(-dt / 500) }; for k in Array(worn.keys) { worn[k]! *= exp(-dt / 2400) }; drift += dt; if drift > 600 { wander(drift); drift = 0 }
        if let m = mood, t >= m.at { mood = nil; body.express(m.kind) } // 等新动作起了手再露，不然被它冲掉
        body.show(act?.f.need, hurry: (act?.w ?? 0) / 3, light: world.light)
        for e in body.step(dt, world, self) {
            guard let a = act, e.id == a.id else { continue }
            if e.done { if !a.stay { a.i += 1; a.way = 0; go() } } else { log?("做不到 \(a.o.id)：\(e.why)"); a.way += 1; go() }
        }
        if let a = act {
            if a.f.cry > 0 && t >= cryAt { body.meow(); cryAt = t + a.f.cry * (0.7 + rnd() * 0.6) }
            if world.get(a.o.id) == nil || a.o.gone || !a.o.here { // 东西没了不算腻；好吃的一口没吃到就没了，失望
                act = nil; if a.f.need == .food && !(did[a.o.id].map { t < $0 + 2 } ?? false) { begin(Act(self, Self.lost, "lost", 1, closing: true)) }
            } else if a.stay {
                ease(a.f.need, (Self.resting + Self.rise[a.f.need]!) * dt)
                if need[a.f.need]! < 0.05 && a.f.always == 0 { close() } else if t > a.shift { // 歇着也有动静：看看听听、打个盹、惦记吃的，偶尔换个姿势；睡着就不换，做个梦
                    if !body.asleep { if rnd() < 0.2 { _ = attempt(a, a.way) } else { a.shift = t + 8 + 17 * rnd(); if let id = does(need[.food]! > 0.6 && rnd() < 0.4 ? .to("longing") : .idle, a.o, Manner(v: 0.9)) { a.id = id } } } else { a.shift = t + 40 + 80 * rnd(); a.id = does(.to("dream"), a.o, Manner(v: 0.6 + 0.6 * rnd())) ?? a.id }
                }
            }
        }
        if held { if act == nil { begin(Act(self, Self.hung, "space", 9, closing: true)) }; return } // 提在半空，别的都先不想
        guard t >= next || act == nil else { return }
        next = t + 0.5; choose(world); if let a = act, a.way > 0 { _ = attempt(a, 0) } // 退而求其次时，一直惦记着最想用的办法
        // 眼睛看哪：先看刚响的，再看手头的；歇着时跟着面前会动的东西
        let o = heard.flatMap { $0.until > t ? $0.thing : nil } ?? (act?.stay == true ? world.things.first { $0 !== self && knows[$0.id] == t && abs($0.vx) > 8 } : act?.o)
        body.look(o?.x == nil ? nil : o!.id)
    }
}
