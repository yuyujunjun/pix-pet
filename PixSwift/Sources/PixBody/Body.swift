// 动作表里 run 的那些行怎么开始、怎么断、怎么回报，和注意、情态、反射。没有第二个调度器
// 规则只有一套：没有锁定就当场接手（从当前姿势和速度）；锁定只来自 plan.locks，表里的 lock 在开始时登记进去
// plan.goal 是“现在算什么姿势、该站在哪”的唯一依据，每个动作都会更新它
import Foundation
private let ALL = Set(AWAKE + NAPS)
private func low(_ p: String) -> Bool { POSE.has(p) && POSE[p].w == 1 }
private func zzz(_ p: Plan) -> Bool { p.goal.pose != "sleep" && NAPS.contains(p.goal.pose) }
/// 有够得着的范围的那些行，按表里的先后
private let REACHERS = ACTION_NAMES.filter { ACTIONS[$0]!.can != nil }
/// 站在 x、朝着 d
private struct Stand { var x: Double, d: Double }

// ---------- 外面看得到的 ----------
extension Life {
    /// 他在哪：左右、前后、脚离地多高；朝哪边
    public var x: Double { plan.at(.x, now) }
    public var z: Double { plan.at(.z, now) }
    public var height: Double { plan.at(.fl, now) + max(0, airborne) }
    public var airborne: Double { plan.airAt(now, true) }
    public var facing: Double { plan.dir2(now) }
    /// 肚子贴着地；胸口的位置，y 离地
    public var flat: Bool { plan.at(.hC, now) < 225 && plan.at(.hP, now) < 225 }
    public var chest: P2 { let p = pose; return P2(p.chest[0], p.v.hC + p.v.fl + max(0, airborne)) }
    /// 正在做哪个意图
    public var doing: Intent? { cur?.i }
    /// 这个动作是不是蹿起来抱
    public func hugs(_ kind: String) -> Bool { ACTIONS[kind]?.hugs ?? false }
    /// 能达到这个目的的动作，各要几秒、多费劲。做不做得成，做的时候才知道
    public func ways(for aim: String) -> [(kind: String, sec: Double, effort: Double)] { ACTION_NAMES.filter { ACTIONS[$0]!.aims.contains(aim) }.map { let a = ACTIONS[$0]!; return ($0, a.long, a.effort) } }
    /// 够到高 up（从脚下算起）的东西有哪些办法：各要几秒才到手（到嘴）。嘴不用起身就碰得着，就只有上嘴；要起身的，够得着的都算
    public func ways(_ mouth: String?, _ up: Double) -> [(kind: String, sec: Double)] {
        let m = mouth.flatMap { ACTIONS[$0] }; if let m, let can = m.can, up <= (can.poses["sit"]?.h[1] ?? -.infinity) { return [(mouth!, m.phase[1])] }
        return REACHERS.compactMap { k in guard let a = ACTIONS[k], let can = a.can, k == mouth || can.part == "paw", up >= can.h[0], up <= can.h[1] else { return nil }; return (k, a.phase[1] + (m != nil && k != mouth ? m!.phase[1] : 0)) } } // 用爪子的，弄下来还得再吃
}

/// 动作里写过的全部目的
public enum Aims { public static let all = Set(ACTIONS.values.flatMap(\.aims)).sorted() }

// ---------- 球、会动的东西 ----------
extension Life {
    /// dt 秒以后球在哪；不给就是停下的地方
    func ball(_ dt: Double? = nil) -> Target? {
        guard let o = thing(toy ?? ballId ?? "ball"), o.x.isFinite else { return nil }
        let on = o.on ?? surfaces[0].id, v = o.v ?? 0, q = o.stop ?? o.x + v * abs(v) / 840, far = q - o.x; var n = 1.0
        if v * far > 0 { let u = 1 - clamp((dt ?? 1e9) * v / 2 / far); n = 1 - u * u }
        return Target(x: dt == 0 ? o.x : o.x + far * n, y: surf(on).y, z: o.z, on: on, h: o.h, r: o.r ?? 46, pos: { _ in o.spot }) }
    /// 按名字或种类找一样会动的东西
    func prop(_ k: String) -> Target? {
        guard let id = objects[k] != nil ? k : order.first(where: { objects[$0]!.kind == k }), let o = objects[id] else { return nil }
        return Target(x: o.x, z: o.z, on: o.on, h: o.h, r: o.r ?? 46, end: o.end ?? 1e9, cues: o.cues, pos: { [unowned self] _ in (self.objects[id] ?? o).spot }) }
    private func need(_ a: Action) -> Target? { a.needs.flatMap { $0 == "ball" ? ball() : prop($0) } }
}

// ---------- 闲着时的小动静 ----------
extension Life {
    /// 各有各的随机数，不打乱其他动作
    private func die(_ k: ReferenceWritableKeyPath<Life, Int>, _ m: Int) -> Double { let was = self[keyPath: k]; self[keyPath: k] = (was != 0 ? was : 1 + abs(Int(plan.seed)) * m % 2147483646) * 16807 % 2147483647; return Double(self[keyPath: k]) / 2147483647 }
    /// 到点了没有，还没定过就先定一个
    private func due(_ k: ReferenceWritableKeyPath<Life, Double?>, _ t: Double, _ first: () -> Double) -> Bool { if self[keyPath: k] == nil { self[keyPath: k] = t + first() }; return t >= self[keyPath: k]! }
    /// 醒着，手头没事，也没在回应谁
    private func free(_ t: Double) -> Bool { idleAt.isFinite && !busy && !asleep && t > plan.t && alone }
    /// 久站的小动静：换一下重心、挪一小步。单独计时，不算意图，来了意图就从半路接过去；看着你时也有。idleAt 无穷大（关掉闲时动作）就没有
    func fidget(_ t: Double) {
        let p = plan; func rnd() -> Double { die(\.fidR, 7919) }
        if !free(t) || p.goal.pose != "stand" || p.at(.w, t) > 0.01 || p.at(.sit, t) > 0.01 || inBoxAt(t) || t < (p.moveTill ?? -1e9) { fidAt = nil; return }
        if !due(\.fidAt, t, { 1.6 + rnd() * 2 }) { return }; _ = rnd(); let back = rnd() < 0.5
        if p.stI != 0 && p.stK == "stand" || stAt.map({ $0 != 0 && $0 < t + 3 }) == true { fidAt = t + 1; return } // 站的重心变化交给 linger，这里只在标准站姿时挪小步
        fidS = -(fidS != 0 ? fidS : back ? 1 : -1); let D = p.scoot(t, fidS, 15 + 8 * rnd()); fidAt = t + D + 2.6 + rnd() * 3.6 }
    /// 停着没事时在几种样子之间换，5～9 秒一次；盯着东西时由那个动作自己换（见 track）
    func linger(_ t: Double) {
        let p = plan, pose = p.goal.pose, kind = pose == "stand" ? "stand" : pose == "sit" ? "sit" : LYING.contains(pose) ? "lie" : nil; func rnd() -> Double { die(\.stR, 4801) }
        guard let kind, free(t), !(inBoxAt(t) && kind == "stand"), t >= (p.moveTill ?? -1e9), kind == "stand" ? p.at(.w, t) + p.at(.sit, t) <= 0.01 : p.at(.w, t) + p.at(.sit, t) >= 0.99 else { stAt = nil; return }
        if p.stK != kind { p.stK = kind; p.stI = 0 }; if !due(\.stAt, t, { 1.4 + 1.6 * rnd() }) { return }
        let n = STAYS[kind]!.count, D = 1.05 / clamp(p.manner().v, 0.7, 1.4); var i = (p.stI + 1 + Int(rnd() * Double(n - 1))) % n
        if i == 2 && kind != "sit" && (p.mood?.sleepy ?? 0) > 0.4 { i = 1 } // 困的时候不精神抖擞地抬头
        let e = p.stay(i, t, D); stAt = e + 4 + 4 * rnd() }
    /// 趴着、揣着、坐着时每 15～25 秒换一次姿势：重心、高矮、前爪、后脚一起变，变完就留在那里。同一姿势有几种，按情绪挑，快慢强弱照 manner
    func settle(_ t: Double) {
        let p = plan, pose = p.goal.pose, lo = pose == "lie" || pose == "loaf", sit = pose == "sit"; func rnd() -> Double { die(\.setR, 6007) }; func wait() -> Double { 15 + 10 * rnd() }
        if !lo && !sit && varI != nil && p.at(.w, t) < 0.01 && p.at(.sit, t) < 0.01 { varI = nil; p.square(t) }
        if !free(t) || !(lo || sit) || p.at(.w, t) + p.at(.sit, t) < 0.99 { setAt = nil; return }
        if !due(\.setAt, t, { varI != nil ? wait() : 6 + 8 * rnd() }) { return }
        let r = rnd(); if sit { setS = -(setS != 0 ? setS : 1) }; let q = p.shift(t, varI ?? 0, r, sit ? setS : 0); varI = q.i; setAt = t + q.D + wait() }
    /// 脸埋着睡时，隔一阵往里再蹭一点。哪些睡姿算埋着脸，看姿势表里头是不是往下压
    private func nestle(_ t: Double) {
        let p = plan; if !idleAt.isFinite || busy || !asleep || !(p.goal[.hdy] < 0 || p.bed()) || t <= p.t || answering { nestAt = nil; return }
        let r = abs(sin(t * 91.7 + Double(p.seed))); if due(\.nestAt, t, { 8 + 10 * r }) { nestAt = t + 14 + 16 * r; p.nuzzle(t) } }
}

// ---------- 反射、注意、情态 ----------
extension Life {
    /// 被戳：两三帧内头、胸顺着力让开，耳朵后压，约 .3 秒回正，表情晚一点跟上。side：手在身体哪一边（1 右 -1 左），k0：轻 .3 平常 1 重 1.6。立刻叠加，不改正在做的事
    public func poke(_ side: Double, _ k0: Double = 1) {
        let p = plan, t = now, m = p.mood ?? Mood(), feel = clamp(1 + 0.35 * (m.arousal - 0.4) + 0.5 * clamp(m.fear) - 0.3 * clamp(m.sleepy), 0.6, 1.5), k = clamp(k0, 0.2, 1.8) * feel * clamp((t - pokeT) / 0.3, 0.12, 1); pokeT = t // 连着戳：上一下还没弹回来，新的就减弱，不叠着跳
        p.mod = nil; p.reflex("touch", t, Reflex(side: side == 0 ? nil : side, k: k, joy: m.joy), p.asleepAt(t) ? "sleep" : p.goal.pose) }
    /// target：“you”、物体名或 nil；w 0～1；glance 0～1 装作没事又忍不住瞟
    public func attend(_ target: String?, _ w: Double = 1, _ glance: Double = 0) {
        plan.mind = nil; guard let target, w > 0.02, !["none", "self", "room"].contains(target) else { attn = nil; return }
        attn = (target, clamp(w), clamp(glance)); aimEye(); plan.driveOn(now) }
    /// 在意的东西此刻在画面哪里，每一步告诉头和眼。东西不在了就不知道看哪
    func aimEye() { guard let q = attn else { return }; plan.mind = Mind(target: thing(q.target).map { $0.nook ? P2($0.x, G + K * 26 - 150) : $0.spot }, you: q.target == "you", w: q.w, glance: q.glance) }
    /// 留意的东西到了身后：头先扭过去，过一会儿它还在后面，就转过身来。闲着站着时才会
    private func turnTo(_ t: Double) {
        let p = plan; guard let E = p.mind, E.w >= 0.6, !(E.glance > 0), !E.you, let q = E.target, !busy, t > p.t, p.goal.pose == "stand", !inBoxAt(t), p.at(.w, t) + p.at(.sit, t) < 0.01, alone else { backAt = nil; return }
        let x = p.at(.x, t), d = p.dir; if (q[0] - x) * d > -190 { backAt = nil; return }
        guard let due = backAt else { backAt = t + 0.5; return }; if t < due { return }
        backAt = t + 2; p.t = t; fence(x); var g = Ask(), o = Ask(); g.x = clamp(x - d * 170, p.room[0], p.room[1]); g.face = -d; o.events = 0; o.pace = "行走"; p.travel([g], o); p.goalNow(); p.moveTill = p.t }
    /// 耳朵、尾尖、甩尾、瞳孔、睁眼由大脑每帧给；nil 就回到身体自己带
    public func affect(_ signs: Signs?) { var m = plan.mood ?? Mood(); m.signs = signs; plan.mood = m; plan.pace = clamp(1 + 0.4 * (m.arousal - 0.4) - 0.25 * m.sleepy - 0.22 * m.doubt - 0.1 * m.fear, 0.6, 1.25); plan.driveOn(now) } // 步速从下一次规划起生效
}

// ---------- 目标 ----------
extension Life {
    /// 方式：k 强弱 .4～1.5，v 快慢 .6～1.6，h 犹豫 0～1，hurry 多急 0～1（走过去时走还是跑），fail 上高台这回失手。没给就由情态定
    func tempo(_ i: Intent) -> Tempo {
        let b = plan.manner(), m = i.manner; func f(_ x: Double?, _ d: Double, _ a: Double, _ z: Double) -> Double { x != nil && x!.isFinite ? clamp(x!, a, z) : d }
        return Tempo(k: f(m?.k, b.k, 0.4, 1.5), v: f(m?.v, b.v, 0.6, 1.6), h: f(m?.hesitate, plan.mood.map { 0.5 * clamp($0.doubt - 0.3) / 0.7 } ?? 0, 0, 1), hurry: f(m?.hurry, 0, 0, 1), fail: m?.fail ?? false, given: m?.k != nil || m?.v != nil) }
    /// 目标的世界 x：外面直接给的 bx、物体、或 x
    func aimX(_ i: Intent) -> Double? { if let b = i.bx, b.isFinite { return b }; if let o = thing(i.objectId) { return o.nook ? o.x - sign(o.x - plan.at(.x, now)) * (o.half - 40) : o.x }; return i.x.map { toWorld($0) } }
    /// 意图里带的、动作用得上的参数，都换成数字：目标在哪、多高，要跳去的那块平面，面前那道沿，做多久，几下，哪一种。高低都从要站的那一层算起
    func ask(_ i: Intent) -> Ask {
        let o = thing(i.objectId), up = surf(deckOf(i)).y; var q = Ask(); q.id = i.objectId; q.at = aimX(i); q.up = up; q.h = (i.h ?? o?.land ?? o?.h).map { $0 - up }; q.top = o?.top.map { $0 - up }; q.z = o?.z; q.r = o?.r; q.side = sideOf(i)
        q.toward = surfaces.first { $0.id == i.toward }; q.on = i.on ?? o?.on; q.hold = i.hold; q.times = i.times; q.style = i.style; q.bursts = i.bursts; q.to = i.x.map { toWorld($0) }; q.haul = { [unowned self] in self.haul($0); return nil }; return q }
    /// 挑哪只爪时看的：东西在前面多远 d、偏向近侧多少 aside，近侧前爪比远侧靠前多少 fore（和这个姿势平常的样子比），上次挑的哪一行 last
    private func feel(_ i: Intent) -> Ask {
        let p = plan, t = now, d = p.dir2(t); var q = ask(i); func ahead(_ c: Foot) -> Double { d * (p.foot(c, t).x - p.home(c, t)[0]) }
        q.d = q.at.map { d * ($0 - p.at(.x, t)) } ?? 370; q.aside = q.z.map { $0 - p.at(.z, t) } ?? 0; q.fore = d < 0 ? ahead(.LF) - ahead(.RF) : ahead(.RF) - ahead(.LF); q.last = hand; return q }
    func sideOf(_ i: Intent) -> Double? { if i.side == 1 || i.side == -1 { return i.side }; let at = i.objectId != nil ? thing(i.objectId)?.x : i.x != nil ? toWorld(i.x!) : i.bx; return at.map { or(sign($0 - plan.at(.x, now)), plan.dir) } }
    /// 不给 objectId 时玩的是哪一样
    func toyOf(_ i: Intent) -> String { thing(i.objectId) != nil ? i.objectId! : i.toy ?? ballId ?? "ball" }
}

// ---------- 受理：换成该做的那一行、检查、叠加类当场做 ----------
extension Life {
    /// 返回回执表示已经处理完，nil 表示照常往下走
    func pick(_ i: Intent) -> Receipt? {
        let p = plan, t = now; func no(_ r: String) -> Receipt { say(i, .rejected, t, r) }; func to(_ k: String) -> Action { i.kind = k; return ACTIONS[k]! }
        guard var a = ACTIONS[i.kind] else { return no("unknown-kind") }; if let pick = a.hand { a = to(pick(feel(i))); hand = i.kind }
        if let pace = i.pace { if GAITS[pace] != nil { if a.gaits { a = to(pace) }; i.pace = nil } else { i.pace = paceOf(pace); if i.pace == nil { return no("unknown-pace") } } }
        if a.nap && p.bed() { a = to("nodOff") } else if a.nap && zzz(p) { a = to(ACTIONS.first { $0.value.to == p.goal.pose }?.key ?? p.goal.pose) } // 侧着、仰着已经睡着：接着睡，不翻回来
        if let why = barred(a, i) { return no(why) }; if let k = a.other, aimX(i) != nil { a = to(k) }
        while let k = a.low, let h = ask(i).h, h < a.can!.h[0] { a = to(k) }; if let k = a.inNook, inBoxAt(t) { a = to(k) }
        guard let run = a.run, a.need == nil else { return nil }; let zz = p.asleepAt(t)
        if let can = a.can { let h = ask(i).h, at = aimX(i), S = surf(deckOf(i)) // 站到那层最靠近的地方也还差多远
            if let at, max(at - min(space[1], S.x1 - 190), max(space[0], S.x0 + 190) - at) > can.d[1] { return no("out-of-reach") }
            if a.tells, let h, h > can.h[1] || h < can.h[0] - 12 { return no("out-of-reach") } }
        if let e = i.expiresAt, !(e > t) { return no("expired") }
        if a.over && zz { return no("asleep") }; if a.from?.first == "sleep" && !zz && !a.dozeOff { return no("not-asleep") }; if let x = i.x, !x.isFinite { return no("invalid-x") }
        if a.needs != nil && need(a) == nil { return no("unsupported-object") }
        if cramped(t) && a.roomy && deckOf(i) == onAt(t) { if !(a.leaps && ball().map { perch($0.x, $0.on) != nil } == true) { return no("no-room") } } // 那个面有没有、上不上得去，受理时统一查
        if !a.over { return nil }; admit(i.id) // 叠加：不打断手头的事
        let r = say(i, .accepted, t), q = tempo(i); say(i, .started, t); p.mod = Mod(k: q.k, v: q.v); p.base = [:]; let D = or(run(p, asked(i, q), t), a.dur); p.mod = nil; layers.append(Layer(id: i.id, b: t + D / q.v)); return r }
    /// 参数带上这回的强弱快慢
    private func asked(_ i: Intent, _ q: Tempo) -> Ask { var o = ask(i); o.k = q.k; o.v = q.v; o.hurry = q.hurry; return o }
    /// 自带动作排好之后：按方式拉伸，记下目标姿势
    func after0(_ T: Double, _ i: Intent, _ keep: Double) {
        let p = plan, q = how; p.pace = keep; guard let c = cur, c.i === i, !c.rep else { return }
        let dash = p.run.map { $0.t0 >= T - 1e-6 } ?? false, trip = !dash && (p.nav.map { $0.t0 >= T - 1e-6 } ?? false), w = abs(p.tr.w.end - p.at(.w, T)) > 0.05
        if !trip && !dash && (abs(q.v - 1) > 0.01 || abs(q.k - 1) > 0.01) { p.warp(T + pre, q.v, q.k); cur!.end = p.t } else if trip && q.given && abs(q.k - 1) > 0.05 { let a = max(T, p.nav!.t0); p.perk(a, max(1.2, p.nav!.t1 - a), q.k - 1) }
        pre = 0; if !trip && !dash && pawUp { p.steady(T) }; pawUp = false; p.goalNow(); if !w { p.moveTill = T } }
    /// 自带动作开始前：先切断，坐着的先站起来，翻着肚皮的先翻回来，犹豫的先犹豫。返回是不是还在走
    func stand(_ i: Intent, _ T: Double) -> Bool {
        let p = plan, h = how.h; pre = 0; if p.bed() || p.sunk(T) > 0.02 { p.take(T); p.t = T; p.go("stand"); return false }
        if p.at(.sit, T) > 0.02 || p.tr.sit.end > 0.5 { p.getUp(T); return false }
        let flop = p.at(.flop, T), paw = max(p.at(.n0, T), p.at(.f0, T), p.at(.k0, T)); var moving = p.cutAt(T)
        if moving && p.running(T) != nil { // 跑着改主意：同方向走就收成走，别的先急停
            let row = ACTIONS[i.kind]!; var flows = row.flow
            if !flows && row.route != nil { let x = p.at(.x, T), to = goalOf(i) ?? x; flows = gaitTo(abs(to - x)) != nil; if !flows { fence(x, p.placeAt(T).deck); flows = p.easeOff(T, clamp(to, p.room[0], p.room[1])) } }
            if !flows { p.stop(T); moving = false } }
        pawUp = paw > 0.002; if paw > 0.05 && !moving { p.t = max(p.t, T) + 0.06 + 0.22 * min(1, paw) } // 先把举着的爪子放下再迈步
        if flop > 0.05 { p.t = T + 0.15 + 0.9 * min(1, flop) }; if !moving && h > 0.08 && !quiet && !p.asleepAt(T) { pre = p.waver(p.t, h, or(sideOf(i), p.dir)) }
        return moving }
}

// ---------- 够得着、过去 ----------
extension Life {
    /// 急着去（a.rush：[步态, 至少隔多远]，从快到慢）：站着、走着、跑着都直接冲向够得着的地方，不先停。隔得近、不用冲就返回 false
    private func charge(_ a: Action, _ i: Intent, _ T: Double, _ k: String) -> Bool {
        let p = plan; guard let rush = a.rush, let at = aimX(i), !inBoxAt(T) else { return false }
        let moving = p.navAt(T).v >= 2, v = moving ? p.tr.x.rate(T, 1e-3) : 0, x = moving ? p.at(.x, T) + sign(v) * p.braking(T).1 : goalFor(a).x, d = moving ? p.dir2(T) : p.dir, D = d * (at - x); if within(a, at, Stand(x: x, d: d)) { return false }
        let s = or(sign(at - x), d), spin = abs(v) < 60 && -D >= max(40, a.can!.d[0]) && -D <= a.can!.turn, r = range(p.at(.x, T), p.placeAt(T).deck), X = clamp(at - s * a.near!, r[0], r[1]) // 按此刻踩着的那层，不按没走完的路要去的那层
        let g = spin ? nil : rush.first { min(abs(X - x), abs(X - p.at(.x, T))) >= $0.far }; if !spin && g == nil { return false }
        if moving { p.cutAt(T) } else { p.take(T); p.t = T + (p.at(.hC, T) - p.goal.hC > 60 && p.goal.pose == "stand" ? 0.34 : 0); if p.goal.pose != "stand" { p.go("stand", a.enter); p.t -= 0.2 } } // 立着的先落下来；坐着趴着的，站到一大半就开始拧
        if spin || !moving && p.dir != sign(X - x) { p.nav = nil; p.wheel(0.6, 0.45) }; if let g { if !moving && !spin && p.t > T + 0.5 { p.t -= 0.3 }; p.runTo(g.gait, X) } // 在身后：先原地一拧身
        turned = T; return again(i, k, end: p.run.map { min(p.t, $0.t1) }, bound: at) }
    /// 路上这一段排好了：走完再看一眼，接着做原来的
    @discardableResult private func again(_ i: Intent, _ k: String, end: Double? = nil, bound: Double? = nil) -> Bool { plan.goalNow(); cur = Doing(i: i, end: end ?? plan.t, name: k, again: true, bound: bound); return true }
    /// 要够的东西在另一边：他在里面就从那一头跳出去；路上挡着、这边站到头也够不着，就绕过去。到了那边再接着做
    private func around(_ a: Action, _ i: Intent, _ T: Double, _ k: String) -> Bool {
        let p = plan, ball = a.needs == "ball" ? self.ball() : nil, x = p.at(.x, T); guard let at = ball?.x ?? aimX(i), a.near != nil || ball != nil else { return false }
        let inn = inBoxAt(T); if inn, !a.leaps, !p.isLow(), let b = den(nil, x), abs(at - b.x) < b.half, astern(b, p.dir, at) { let moving = stand(i, T); _ = p.enter(T, Life.upright, moving: moving, go: true); p.pivot(); return again(i, k) }
        guard let b = inn ? den(nil, x) : between(x, at, 0), !(inn && (a.leaps || abs(at - b.x) < b.half)) else { return false }
        let r = b.half + 365, s = sign(at - b.x), to = b.x + s * r; if to < space[0] || to > space[1] { return false } // 那一头在墙外，没有落脚的地方
        if !inn && within(a, at, Stand(x: b.x - s * r, d: s)) { return false }
        let moving = stand(i, T); _ = p.enter(T, Life.upright, moving: moving, go: true); cross(s * (at - b.x) > r ? at : to); return again(i, k) }
    /// 正够着，目标慢慢挪开了：脚底下倒着碎步跟过去，手头的动作不停。坐着跟不了，就站起来接着做
    private func trail(_ t: Double) {
        let p = plan; guard let c = cur, c.rep, let a = ACTIONS[c.name!], a.keeps, let x = aimX(c.i), !p.isLow(), t >= c.a, t >= (p.hopT ?? 0), !(p.tr.sip.end < 1 && p.tr.sip.rate(t) < 0), let s = p.sip else { return }
        let d = p.dir, off = d * (x - p.goal.x) - PixBody.stance(s.h + s.oh).d
        if p.goal.pose != "stand" { if !fits(a, c.i, p.goal.pose) { turned = t; redo(c, t) }; return }
        if abs(off) < 105 { return } // 探身够得着就不挪脚
        let r = range(p.goal.x), X = clamp(p.goal.x + d * off, r[0], r[1]); if (X - p.goal.x) * d * off < 30 { return }; p.hopT = scoot(X, t) + 0.06; p.goalNow() }
    /// 放下手头这一段，重新看一眼再做；做不了就还照原来的
    private func redo(_ c: Doing, _ t: Double) { cur = nil; var q = c; q.again = true; if !chain(q, t) { cur = c } }
    /// 从 t 起，朝向不变，几下碎步挪到 X。返回挪完的时刻
    private func scoot(_ X: Double, _ t: Double) -> Double { let p = plan, dx = p.dir * (X - p.goal.x), n = ceil(abs(dx) / 165); p.hops(t, dx, n).lay(.x, t, [[0.34 * n, p.dir * dx]]); return t + 0.34 * n }
    /// 够不够得着，只有这里算，只看此刻，不记结果：站在 g，东西在 at、比脚下高 h（不给就不管高低）。能够到的范围在动作表里，有的姿势另有一段；slack 放宽多少
    private func within(_ a: Action, _ at: Double, _ g: Stand? = nil, pose: String? = nil, h: Double? = nil, slack: Double = 0) -> Bool {
        let D = (g?.d ?? plan.dir) * (at - (g?.x ?? plan.goal.x))
        if let can = a.can { let r = can[pose]; return D >= r.d[0] - slack && D <= r.d[1] + slack && (h == nil || h! >= r.h[0] && h! <= r.h[1]) }
        if let r = a.reach { return D >= r[0] - slack && D <= r[1] + slack }
        guard let near = a.near else { return false }; return D >= (a.ball ? 100 : near - 95) - slack && D <= near + 55 + slack } // 拨球近了会自己退半步
    /// 这个姿势够得着吗：有的姿势只够得着一段高低（can 里写着姿势名的那一项）
    private func fits(_ a: Action, _ i: Intent, _ pose: String) -> Bool { guard a.can?.poses[pose] != nil else { return true }; let q = ask(i); guard let h = q.h, let at = q.at else { return true }; return within(a, at, pose: pose, h: h) }
    /// 冲到半路，或者正够着的时候，目标挪开了：改道再去
    private func reroute(_ t: Double) {
        let p = plan; guard let c = cur, let a = c.name.flatMap({ ACTIONS[$0] }), a.rush != nil else { return }
        if c.bound == nil && (c.again || c.to != nil || a.sure && t > c.a + a.phase[0] / c.v) || t - turned < 0.4 || p.airAt(t, true) > 0 { return } // 正刹车、正往台上去（跳上去还是失手滑下来都一样），停稳了自己会再看
        guard let x = aimX(c.i) else { return }
        if c.bound == nil && !a.keeps && p.bites.contains(where: { $0.id == c.i.objectId && $0.t > c.a && $0.t <= t }) { return } // 已经碰到了，它挪开是应该的
        let fell = !a.keeps && c.high.map { q in ask(c.i).h.map { abs($0 - q) > 90 } ?? false } == true // 正够着手里的，松手掉下去了
        if c.bound != nil ? abs(x - c.bound!) < 120 : within(a, x, slack: 60) && !fell { return }; turned = t; redo(c, t) }
    /// 做这个动作时会处在什么姿势、什么位置（不改计划）
    private func goalFor(_ a: Action) -> Goal { let p = plan, g = p.goal!, t = p.t; guard let from = a.from, !from.contains(g.pose) else { return g }; p.t = now; let q = p.aim(from[0]); p.goal = g; p.t = t; return q }
    private func reach(_ T: Double, _ a: Action) -> Bool {
        guard let b = ball() else { return false }; let p = plan, g = goalFor(a), z = (b.z ?? 72) - 72; if a.leaps && ((b.on ?? p.deck.id) != p.deck.id || inBoxAt(T)) { return springs(b.x, b.on) }
        if abs(b.y - surf(onAt(T)).y) > 60 { return false }; return within(a, b.x, Stand(x: g.x, d: p.dir), slack: 30) && abs(z - (g.z - 26)) < 45 }
    /// 东西在别的面上，从这里就能直接扑过去吗
    private func springs(_ X: Double, _ on: String?, _ x: Double? = nil, _ d: Double? = nil) -> Bool { let x = x ?? plan.tr.x.end, d = d ?? plan.dir, D = d * (X - x); return D > 390 && D < POUNCE.dist[1] && vault(X, on, x, d) != nil }
    /// 在这个面上站到哪、朝哪边，就能扑到别的面上的它。太近了就往后挪一点，在身后就转过去；怎么站都扑不到返回 nil
    func perch(_ at: Double, _ on: String?) -> (x: Double, side: Double)? { let p = plan, x = p.tr.x.end, D = at - x, s = or(sign(D), p.dir), r = range(x), X = p.nook != nil ? x : clamp(at - s * clamp(abs(D), 430, 0.9 * POUNCE.dist[1]), r[0], r[1]); return !(p.nook != nil && s != p.dir) && springs(at, on, X, s) ? (X, s) : nil }
}

// ---------- 开始、接着做、回报 ----------
extension Life {
    /// 表里写着 run 的动作。返回 false 表示这一行是走过去、换姿势那一类，不归这里
    func startRep(_ i: Intent, _ T: Double) -> Bool {
        let p = plan, sat = p.at(.sit, T) > 0.02 || p.tr.sit.end > 0.5, row = ACTIONS[i.kind]!, k = sat ? row.sit ?? i.kind : i.kind, a = ACTIONS[k]!; guard let run = a.run, row.need == nil || sat && row.sit != nil else { return false }
        let q = how, moving = p.navAt(T).v >= 2, pose = ALL.contains(k); cutT = T; pre = 0; toy = toyOf(i); i.toy = toy; say(i, .started, T); var t0 = T // 从头到尾认这一个
        if !moving { p.anew(T) } // 够不够得着，按此刻站的地方算，不按没走完的路的终点算
        if !moving && a.rush != nil && a.can?.part == "paw" && p.crouched(T), let x = aimX(i), p.dir * (x - p.goal.x) > 0 { p.take(T); p.t = T; p.mod = nil; p.wind(asked(i, q), 330, 390, clamp(q.k, 0.8, 1.2)); cur = Doing(i: i, end: p.t, name: k, again: true, rep: true, a: T); return true } // 压低了盯着它：先蓄势，再看一眼，蹬出去
        if around(a, i, T, k) || charge(a, i, T, k) { return true }
        if moving { p.cutAt(T); if a.flow { p.about(T, true) } else { (a.rush != nil ? p.swing(T, aimX(i) ?? 0) : p.stop(T)).settled() }; p.goalNow(); t0 = p.t }; p.t = t0
        let ball = a.ball ? self.ball() : nil, at = ball?.x ?? aimX(i), can = a.needs == "ball" ? a.spot : a.near, g0 = goalFor(a).x; var hem = false, far = false
        if let at {
            if a.keeps, let spot = can { let s0 = or(sign(at - g0), p.dir), wall = range(g0), away = at + s0 * spot; hem = s0 * (at - g0) < spot - 105 && s0 * (clamp(at - s0 * spot, wall[0], wall[1]) - at + s0 * spot) > 105 && clamp(away, wall[0], wall[1]) == away } // 贴得太近又没有退路：换到它另一头去
            far = hem || a.near != nil && !inBoxAt(T) && !(i.tries != 0 && ball == nil && a.can == nil) && !within(a, at, Stand(x: g0, d: p.dir)) }
        if a.needs == "ball" && !reach(t0, a) || far { approach(a, i, T, k, t0, moving, at: far ? at : nil, z: ball?.z, spot: can!, hem: hem); return true } // 够不着就先走到够得着的地方
        var o = asked(i, q); o.at = at; o.ball = ball != nil; o.thing = need(a);
        if !moving { p.anew(t0) }
        func off() -> Bool { !a.live && a.from != nil && (!a.from!.contains(p.goal.pose) || !fits(a, i, p.goal.pose)) } // 现在的姿势做不了
        let dozy = POSE[p.goal.pose].blink > 0.9, wavers = q.h > 0.08 && !a.reply && !p.coiled(T), tp = a.lip ? nil : pose ? k : off() ? a.from![0] : nil // 要先走到沿边的，不直接套姿势
        let half = !moving && (p.moveTill ?? T) > t0 + 0.05 && p.goal.pose != "flat", b = a.needs == "ball" && !a.leaps ? self.ball() : nil; p.toeline = b.map { $0.x - p.dir * ($0.r + 50) }
        if let tp, tp != p.goal.pose, half, !(low(tp) && low(p.goal.pose)) { p.anew(t0); let d = p.goal.m != 0 ? -p.goal.m : p.dir; p.cutAt(t0, true); p.dir = d; p.turnInto(tp, t0) } // 上一个姿势换到一半：从半路直接去新的，不先换完
        else if !a.live || dozy || was != nil || wavers { p.take(t0) } // 手头的事没做完就被换掉，先接过来，不留它后半截
        if wavers && !moving && p.goal.pose != "sleep" { p.waver(t0, q.h, or(o.side, p.dir)) }
        if a.live && dozy && !a.limp { if a.reply { p.prick(t0, 0.8) }; p.go(POSE[p.goal.pose].wake ?? "lie", 0.9 + 0.5 * abs(p.at(.flop, t0))) } // 睡着、正要睡着：先醒过来趴着，再做；趴在台边的就在那儿醒
        if off() { if a.reply { p.prick(t0, 0.8) }; p.go(a.from![0], or(a.enter, a.reply ? 0.95 : 0)); p.t -= a.early ?? 0 }
        p.toeline = nil; var A0 = p.t; let slow = a.fixed && a.needs == nil && !a.ball && a.lock.isEmpty, v = pose || a.fixed && !slow ? 1 : q.v
        p.mod = a.fixed || pose ? nil : Mod(k: q.k, v: q.v); p.base = [:]; p.lead = 0; fence(); o.lip = lipOf(o.on)
        if a.edge != nil, o.lip == nil { p.mod = nil; p.settled(); quiet = false; say(i, .cancelled, T, "no-edge"); cur = nil; return true } // 答应时有沿，接过上一个动作后脚下已经换了一层
        _ = run(p, o, T); A0 += p.lead; p.lead = 0; p.mod = nil; p.live = nil; p.steady(T)
        if (pose || slow) && abs(q.v - 1) > 0.01 { p.warp(A0, q.v, 1); if pose { p.moveTill = p.t } } // 爪子要对准的动作只整体变快变慢，不改幅度
        if p.more == nil { for l in a.lock { p.lock(A0 + l[0] / v, A0 + l[1] / v, k) } }
        p.down = p.isLow(); p.awake = !p.down; misses.removeAll { $0 <= T - 10 }; cur = Doing(i: i, end: p.t, name: k, rep: true, a: A0, v: v); cur!.high = o.h; staged(q.k); return true }
    /// 走到够得着的地方去。at 要去弄的东西在哪，nil 就是球；hem 从它另一头来
    private func approach(_ a: Action, _ i: Intent, _ T: Double, _ k: String, _ t0: Double, _ moving: Bool, at: Double?, z: Double?, spot: Double, hem: Bool) {
        let p = plan, b = at != nil ? nil : ball(), bz = at != nil ? z : b?.z; i.tries += 1; if moving && a.rush != nil && i.tries < 3 { again(i, k); return } // 冲过了头：刹住再看，多半一拧身就够着
        guard let bx = at ?? b?.x, i.tries <= 3 else { quiet = false; say(i, .cancelled, T, at ?? b?.x != nil ? "out-of-reach" : "object-gone"); if !moving { p.take(t0) }; cur = nil; return }
        if !moving { p.take(t0) }; if p.goal.pose != "stand" { p.go("stand") }
        let top = a.leaps && b?.on != nil && b!.on != p.deck.id ? perch(bx, b!.on) : nil, s = top?.side ?? or(sign(bx - p.goal.x), p.dir), r = range(p.goal.x), here = top != nil ? abs(top!.x - p.goal.x) < 30 : !hem && within(a, bx, Stand(x: p.goal.x, d: s)) // top：从这个面上直接扑下去
        let D = spot + (a.near == nil ? a.from?.first == "sit" ? 35 : a.from?.first == "lie" ? 30 : 0 : 0), X = top?.x ?? clamp(bx - s * D, r[0], r[1]), side = top != nil || !hem && (here || within(a, bx, Stand(x: X, d: s))) ? s : -s // 从近的这一侧；这一侧站不下，才从另一头来
        fence(); let to = side == s ? X : clamp(bx + s * D, r[0], r[1]), Z = clamp((bz ?? 72) - 46, -90, 120)
        let D0 = p.dir * (bx - p.goal.x), Db = min(D, 400), back = bx - p.dir * Db // 就在脚边、肚子底下
        if top == nil && !hem && !inBoxAt(T) && D0 > -130 && D0 < Db - 30 && clamp(back, r[0], r[1]) == back && between(back, p.goal.x, 0) == nil { p.t = scoot(back, p.t); p.goalNow() } // 面朝着往后退几步就够得着：不转身，也不走开绕一圈
        else if (here || urge() != 0 && side == s) && p.dir != s { p.wheel(0.85 - 0.25 * how.hurry, 0.45); i.tries -= 1 } // 在背后，转过身就够得着，或者急：先原地拧过去再看
        else if urge() != 0 && !moving && side == s && abs(X - p.goal.x) < 330 { p.t = scoot(X, t0) }
        else if !hie(to, Z, side, i.pace) { var o = Ask(); o.events = 0; o.pace = i.pace ?? "快走"; p.arrive(to, Z, side, o) }
        again(i, k) }
    /// 一个意图分几段走：上一段完了接下一段，对外还是同一个意图
    func chain(_ c0: Doing, _ T: Double) -> Bool {
        let p = plan; var c = c0; fence(p.at(.x, T), p.placeAt(T).deck)
        if let on = c.on, on.grab != nil ? grab(c) == nil : slipped(on) { if on.miss != nil { c.i.tries += 1 }; c.on = nil; c.again = true }
        if let on = c.on {
            var q: Ask? = Ask(); if on.grab != nil { q!.x = grab(c) } else if on.miss != nil { q = landing(on.x) } else { q!.x = on.x }
            p.t = T; p.mod = nil; p.base = [:]; c.on = nil; cur = c; if let q { if on.do == "strike" { p.strike(q) } else { p.hugBall(q) } } else { p.whiff() }; staged(tempo(c.i).k); return true }
        if void(c) { p.take(T); p.t = T; return false }
        if !c.again || c.i.expiresAt.map({ $0 <= T }) == true { return false }
        how = tempo(c.i); quiet = true; defer { quiet = false }; if c.to != nil { next = c.i; nextBy = T + 1; start(T); return true }; return startRep(c.i, T) }
    /// 蓄足了势，抬眼一看东西没了：不扑了，站起来
    func void(_ c: Doing) -> Bool { c.again && c.rep && c.i.objectId != nil && thing(c.i.objectId) == nil }
    /// 伸爪前再看一眼：爪子到的那一刻它会在哪。够不着返回 nil
    private func grab(_ c: Doing) -> Double? { ball(c.on!.grab).flatMap { within(ACTIONS[c.name!]!, $0.x, slack: 40) ? $0.x : nil } }
    /// 动作自己分了段：记下手头这一段到哪、下一段是什么、和球的约定
    private func staged(_ k: Double) { let p = plan; cur!.end = p.t; cur!.on = p.more; p.more = nil; task = p.wantBall.map { Hold($0) }; task?.k = clamp(k, 0.6, 1.35); p.wantBall = nil }
    /// 落爪了没按着：等落稳，当场改成找
    private func missed(_ t: Double) {
        guard let h = task, cur != nil, let on = h.w.pin ?? h.w.carry, t >= on[0] else { return }; let p = plan
        pinned(t, ball(0).map { P2($0.x, max(0, ($0.h ?? 50) - 50 - ($0.h == nil ? 0 : p.at(.fl, t)))) }); if h.hit == true || t < h.w.free ?? -.infinity { return }
        p.take(t); p.t = t; if h.w.empty == "lost" { p.lost() } else { p.whiff() }; staged(tempo(cur!.i).k) }
    /// 蓄着势，它滚到身后去了
    private func slipped(_ on: More) -> Bool { on.miss != nil && ball(0).map { plan.dir * ($0.x - plan.tr.x.end) < 60 } == true }
    /// 起跳这一刻落在哪：按目标此刻的快慢算提前量。扑不到返回 nil。x 是盯上它的时候它在哪
    private func landing(_ x: Double?) -> Ask? {
        let b = ball(0); var at = b?.x ?? x!, on = b?.on, T = 0.7, r: Ask?
        for _ in 0..<3 { if let b = ball(T) { at = b.x; on = b.on }; guard let v = vault(at, on) else { return nil }; r = v.ask; T = 0.19 + v.T }
        r!.at = at; return r }
    /// 嘴、爪子真的凑到了才算碰到：目标刚挪开、还没跟上的那一下不报
    func meets(_ n: Int) -> Bool {
        let p = plan, q = p.bites[n]; if let ok = q.ok { return ok }; guard let o = thing(q.id) else { return false }
        let s = p.pose(q.t), fl = p.at(.fl, q.t), paw = q.part == "paw", h = o.h ?? 40, lo = lineOf(o.z, h - fl), hi = lineOf(o.z, (o.top ?? h) - fl) // 竖着的面从 h 到 top 都碰得着
        let at = paw ? [Foot.LF, .RF].map { let c = s[$0].foot; return P2(c.x, G + K * c.z - c.h - 40) } : [mouthAt(s, q.out)]
        let ok = at.contains { Foundation.hypot($0[0] - o.x, $0[1] - clamp($0[1], hi, lo)) < (paw ? 78 : 46) }; p.bites[n].ok = ok; return ok }
    /// 冲着东西去的动作，做完了一下都没碰到，就是空了
    func emptied(_ c: Doing, _ T: Double) -> Bool {
        let a = ACTIONS[c.name!]!, p = plan; if a.tells, let id = c.i.objectId, task?.hit != true, !p.bites.indices.contains(where: { p.bites[$0].id == id && p.bites[$0].t > c.a && p.bites[$0].t <= T && meets($0) }) { return true }
        return misses.contains { $0 >= c.a && $0 <= T } }
    /// 这一步里开始或结束的叫声、碰到嘴的东西。和 contacts 一样逐步给，不攒着
    private func listenTo(_ a: Double, _ b: Double) {
        let p = plan; sounds = []
        for q in p.voice { if q.a > a && q.a <= b { sounds.append(Sound(kind: q.kind ?? "meow", loud: q.k, a: q.a, b: q.b, start: true)) }; if q.b > a && q.b <= b && q.kind == nil { sounds.append(Sound(kind: "meow", loud: q.k, a: q.a, b: q.b, start: false)) } } // 打颤一阵只报开始
        for n in p.bites.indices where p.bites[n].t > a && p.bites[n].t <= b && meets(n) { contacts.append(Contact(entity: p.bites[n].id!, part: p.bites[n].part, impulse: P3(0, 0, 0))) } }
    /// 每一步推进完：跟着目标挪、改道、补脚，再报碰到什么
    func after(_ was: Double) {
        let p = plan, t = now; if t > was { trail(t); reroute(t); p.tread(t) }
        var at: [String: (x: Double, h: Double?)] = [:]; for id in [p.chase?.id, p.sip?.id] { if let id, let o = objects[id] { at[id] = (o.x, o.h) } }; trackAimed(p, min(t - was, 0.1), at, t)
        listenTo(was, t); missed(t); turnTo(t); nestle(t)
        if !layers.isEmpty { for q in layers where t >= q.b { tell(q.id, .completed, q.b) }; layers.removeAll { t >= $0.b } } }
}
