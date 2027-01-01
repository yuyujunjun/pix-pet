// 动作表：他会做的每一件事一行，只有这一张。身体收命令、排队、判断够不够得着，都只看行里写了什么，不认名字。时刻都是动作开始后的秒数（v = 1）。
// 三种做法，每行有其一：
//   run(p, q, T)      就在这里做。p 身上的计划，q 强弱快慢和目标（见 Life.ask），要用的位置都在里面
//   path(p, k, a, i)  一路走着、跑着做，返回时长。i.at 要去哪
//   need              只换姿势、走过去，再放一段现成的：route 走不走（always 一定、maybe 给了去处才走、nook 去那处凹进去的地方跟前），play 到位后放哪段（按姿势），still 本来就是这个姿势时放哪段，same 那时回执写什么，
//                     atNook 走到凹处跟前做什么，end 走到以后顺带的，sit 坐着时改做哪一行
//   legs              照命令里的 route 一段接一段跑，中间不停：上下台面、跑到哪、冲到墙边蹬回来。身体排路，动画出招
//   call              应一声：值是指定怎么应，nil 由身体看着办（calls 说这一行是应一声）
// target：命令里的 objectId 怎么用。object 冲着那件东西做；place 只取它在哪，走过去；不写就用不上，忽略。
// dur 时长，phase [预备止, 生效止]，lock 打断不了的区间；from 能从哪些姿势开始（先写的优先，不写什么姿势都行），enter 从别的姿势换过来最多几秒。
// live 从当时的样子直接接着做，不先回到标准姿势；over 叠在手头的事上面做；reply 是对你的回应，不犹豫；fixed 只整体快慢，不改幅度（爪子要对准东西）；dozeOff 醒着也能直接做，做着做着就睡；limp 睡着也直接做，不先醒过来趴好。
// 够得着：near 站在离目标多远；can { part 用嘴还是爪, d [近, 远], h [低, 高], turn 在身后多远以内会自己拧身，姿势名: 那个姿势另有的范围 }；needs 没有这东西就做不了，reach、spot 是它该在的范围和最合适的地方；ball 有球就真的碰球；leaps 够不着可以扑过去；hugs 蹿起来两只爪子抱住。
// tells 碰没碰到要回报；keeps 目标慢慢挪就跟着；sure 一出手就做完，目标跑了也不改道；rush [[步态, 至少隔多远]…] 急着去时怎么冲；edge 面前要有道这么高的沿；to 做完是哪个姿势（和行名不同的才写）；lip 要搭在台沿上，搭哪一头，身子中点离沿多远，地板上没有沿。
// low 目标太低时改做哪一行；other 给了别的目标时改做哪一行；inNook 在凹处里面时改做哪一行；roomy 要宽敞地方，凹处里、窄台上施展不开；ground 要到地板上做；flow 行进中直接换过去，不先停；gaits 走法可以直接给步态名；must 没说去哪就不做；hand 用哪只爪、怎么伸，按此刻的样子挑一行（见 Life.feel），只写了 hand 的行自己不做，挑出来的去做；away 走到画面外，身体受理时把 to、back 算好放进命令。
// 行尾 .cost(多费力, 多久)：大脑在几个办法里挑时看这两个数。
import Foundation
private let ANY: [String]? = nil, SIT = ["sit"], ON4 = ["stand"], LIE = ["lie"], LOW = ["lie", "loaf"], EVERY = ["stand", "sit", "lie", "loaf"] // ON4：四脚站着
private let LIP = [150.0, 420.0] // 能搭着沿够的沿高
/// 一行。cost：多费力（1 = 走一秒）、连换姿势一共多久
private struct Row { let id: String; var a: Action; func cost(_ effort: Double, _ sec: Double) -> Row { var r = self; r.a.effort = effort; r.a.sec = sec; return r } }
private typealias Set = (inout Action) -> Void
private func row(_ id: String, _ set: Set) -> Row { var a = Action(); set(&a); return Row(id: id, a: a) }
private func act(_ id: String, _ name: String, _ from: [String]?, _ dur: Double, _ prep: Double, _ active: Double, _ run: @escaping (Plan, Ask, Double) -> Void, _ set: Set = { _ in }) -> Row {
    row(id) { $0.name = name; $0.from = from; $0.dur = dur; $0.phase = [prep, active]; $0.run = { p, q, T in run(p, q, T); return nil }; set(&$0) } }
/// 叠在手头的事上面做的，做几秒由它自己说
private func actOver(_ id: String, _ name: String, _ from: [String]?, _ dur: Double, _ prep: Double, _ active: Double, _ run: @escaping (Plan, Ask, Double) -> Double, _ set: Set) -> Row {
    row(id) { $0.name = name; $0.from = from; $0.dur = dur; $0.phase = [prep, active]; $0.run = run; set(&$0) } }
private func live(_ a: inout Action) { a.live = true }
private func over(_ a: inout Action) { a.over = true }
private func reply(_ a: inout Action) { a.live = true; a.reply = true }
private func fixed(_ a: inout Action) { a.fixed = true }
private func hasty(_ a: inout Action) { a.target = "object"; a.enter = 0.5; a.rush = [("zoom", 640), ("trot", 125)] }
/// 走到哪：给 travel 的一站
private func stop(_ x: Double, z: Double? = nil, face: Double? = nil) -> [Ask] { [Ask().with { $0.x = x; $0.z = z; $0.face = face }] }
private func way(_ pace: String?, _ events: Double? = nil, end: String? = nil) -> Ask { Ask().with { $0.pace = pace; $0.events = events; $0.end = end } }

// —— 一路走着做的 ——
/// 低身潜行：和走路同一套步子。冲着一样东西去的，摸到一扑的距离就伏下来盯着
private func sneak(_ pl: Plan, _ tr: Tracks, _ a: Double, _ i: Ask) -> Double {
    let x = tr.x.end, prey = i.x == nil ? i.at : nil, s = prey.map { or(sign($0 - x), pl.dir) } ?? 0
    if prey == nil || abs(prey! - x) > 560 { pl.travel(stop(clamp(prey.map { $0 - s * 400 } ?? i.at ?? x - pl.dir * 600, pl.room[0], pl.room[1]), face: prey != nil ? s : truthy(i.face) ? i.face : nil), way("潜行")); pl.t -= prey == nil ? 0 : 0.5 }
    if prey != nil { pl.goalNow(); pl.crouch(i) }; return max(0.05, pl.t - a) }
private func running(_ n: String) -> Row {
    row(n) { $0.name = GAITS[n]!.label; $0.need = ON4; $0.target = "place"; $0.flow = true; $0.inNook = "walk"; $0.path = { pl, k, a, i in
        let x = pl.navAt(pl.t).v >= 2 ? pl.at(.x, pl.t) : k.x.end, lo = pl.room[0], hi = pl.room[1], far = i.at ?? (x - lo > hi - x ? max(lo, x - 1100) : min(hi, x + 1100))
        pl.runTo(n, clamp(far, lo, hi), Ask().with { $0.v = i.manner.map { clamp($0.v, 0.8, 1.2) } ?? 1; $0.z = i.z; $0.face = i.face }); return max(0.05, pl.t - a) } } }
/// 领路：竖着尾巴往那儿走，走几步就回头盯你一眼，跟上了再走；到了也回头看你。步子和停顿在走法表里（WALKS 领路、STOPS 回头）
private func leadOn(_ pl: Plan, _ k: Tracks, _ a: Double, _ i: Ask) -> Double { pl.travel(stop(clamp(i.at!, pl.room[0], pl.room[1])), way("领路")); pl.see(pl.t - 0.5, 1.3); pl.t += 0.9; return pl.t - a }
/// 不耐烦（annoyed）：压耳、甩尾、扭头就走；没兴趣（bored）：看一眼，慢悠悠转身走开
private func leave(_ pl: Plan, _ k: Tracks, _ a: Double, _ i: Ask) -> Double {
    let cross = i.style != "bored", T = pl.t, x = k.x.end, d = pl.dir, D = i.far ?? 560; func room(_ q: Double) -> Double { clamp(q, pl.room[0], pl.room[1]) }
    var to = room(x - d * D); if abs(to - x) < 260 { to = room(x + d * D) }
    if cross {
        pl.mod = nil
        pl.ears(T, [[0.12, 1.15, out], [1.1, 0.95], [2, 0.3], [2.6, 0]]).key(.mad, T, [[0.13, 1, out], [1.4, 0.9], [2, 0]]).key(.lash, T, [[0.25, 0.55, out], [2.2, 0.45], [3, 0]]).key(.hdy, T, [[0.14, -22, out], [0.5, -8], [1.4, 0]])
    } else { pl.key(.squint, T, [[0.2, 0.45], [1.2, 0.45], [1.8, 0]]) }
    pl.t = T + (cross ? 0.3 : 0.55); let z = clamp(k.z.end - 70, -90, 40)
    if !i.hie!(to, z) { pl.travel(stop(to, z: z), way(cross ? "行走" : "慢走", 0)) }
    return pl.t - a
}
/// 走到画面外，在外面待一会儿，再走回来。to、back 是世界坐标，away 在外面几秒
private func outing(_ pl: Plan, _ k: Tracks, _ a: Double, _ i: Ask) -> Double {
    let x = i.back ?? k.x.end, z = clamp(k.z.end, -90, 60); if !i.hie!(i.to!, z) { pl.travel(stop(i.to!), way(nil, 1)) }
    let b = pl.t; pl.t += i.away ?? 3; pl.st("在画面外", b, pl.t); if !i.hie!(x, z) { pl.travel(stop(x, z: z), way(nil, 1, end: "张望")) }
    return pl.t - a
}
private func overhang(_ id: String, _ name: String, _ to: String, _ dur: Double, _ set: Set = { _ in }) -> Row { act(id, name, nil, dur, dur * 0.2, dur * 0.85, { p, q, _ in p.overhang(to, q) }) { $0.to = to; $0.lip = true; set(&$0) } }
/// 在台边摆好这个姿势，就着它睡着
private func dozing(_ id: String, _ name: String, _ to: String, _ lip: Bool = true) -> Row { let z = POSE[to].nap!; return act(id + "Nap", name + "睡", ON4, 5.5, 1.5, 4.8, { p, q, _ in p.overhang(to, q).go(z) }) { $0.to = z; $0.lip = lip; $0.dozeOff = true; $0.aims = ["sleep", "nap"] }.cost(1.4, 5.5) }
private func nap(_ id: String, _ name: String, _ to: String, _ set: Set = { _ in }) -> Row { act(id, name, NAPS, 4, 0.6, 3.4, { p, _, _ in p.turnOver(to) }) { $0.dozeOff = true; set(&$0) } }

/// 姿势
private func rows0() -> [Row] { [
    act("stand", "站", ANY, 1.15, 0.2, 1.05, { p, _, _ in p.go("stand") }).cost(0, 0.02),
    act("sit", "坐", ANY, 1.15, 0.2, 1.05, { p, _, _ in p.go("sit") }).cost(0.46, 1.15),
    act("lie", "趴", ANY, 1.5, 0.25, 1.35, { p, _, _ in p.go("lie") }) { $0.aims = ["rest"] }.cost(0.6, 1.5),
    act("loaf", "揣手趴", ANY, 1, 0.25, 0.9, { p, _, _ in p.go("loaf") }) { $0.aims = ["rest"] }.cost(0.6, 1.5),
    act("sleep", "睡", ANY, 1, 0.25, 0.9, { p, _, _ in p.go("sleep") }) { $0.need = ["sleep"]; $0.still = { $0.dropOff() }; $0.same = "already-asleep"; $0.sit = "sleep"; $0.nap = true }.cost(0, 0.02),
    row("rest") { $0.name = "趴下"; $0.need = LIE; $0.still = { $0.relax() }; $0.same = "already-resting"; $0.sit = "lie" }.cost(0, 0.02),
    row("wake") { $0.name = "起来"; $0.need = ON4; $0.same = "already-awake" }.cost(0, 0.02),
] }
/// 睡着
private func rows1() -> [Row] { [
    nap("curl", "蜷着睡", "sleep") { $0.aims = ["sleep", "nap"] }.cost(0, 0.3),
    nap("side", "侧躺睡", "side") { $0.aims = ["sleep"] }.cost(0.01, 4),
    nap("back", "仰着睡", "back") { $0.aims = ["sleep"] }.cost(0.01, 4),
    nap("bellySleep", "肚皮朝天睡", "bellySleep") { $0.aims = ["sleep"] }.cost(0.01, 4),
    nap("coverOne", "一只爪捂着眼睡", "coverOne") { $0.aims = ["nap"] }.cost(0.2, 3),
    nap("coverTwo", "两只爪捂着脸睡", "coverTwo") { $0.aims = ["nap"] }.cost(0.39, 3),
    act("donut", "团成圆睡", ON4, 5, 0.6, 4, { p, _, _ in p.curlUp() }) { $0.to = "donut"; $0.dozeOff = true; $0.aims = ["sleep", "nap"] }.cost(2, 4.6),
    act("curlArm", "蜷着用前臂搭鼻子睡", ON4, 8, 0.6, 7, { p, _, _ in p.curlUp().turnOver("curlArm") }) { $0.to = "curlArm"; $0.dozeOff = true; $0.aims = ["sleep", "nap"] }.cost(2.2, 7.6),
    act("turnOver", "睡梦里翻身", NAPS, 4, 0.6, 3.4, { p, _, _ in p.turnOver() }) { $0.aims = ["stir"] }.cost(0.2, 3),
    act("nudge1", "睡着碰一下", NAPS, 2.4, 0.1, 1.9, { p, _, _ in p.nudge(p.t) }) { $0.aims = ["stir"] }.cost(0.01, 2.4),
    act("dream", "做梦", NAPS, 5, 0.4, 4.5, { p, q, _ in p.dream(q) }) { $0.aims = ["dream"] }.cost(0.02, 5), // hold 做几秒
    act("rouse", "醒来", ["sleep"], 5.6, 0.5, 4.2, { p, _, _ in p.rouse(p.t) }).cost(0.3, 5.6),
    act("doze", "打盹", LOW, 6.8, 0.25, 6.5, { p, _, _ in p.doze() }) { $0.aims = ["idle"] }.cost(0.02, 6.8),
] }
/// 走、跑、跳
private func rows2() -> [Row] { [
    row("walk") { $0.name = "走过去"; $0.need = ON4; $0.route = "always"; $0.target = "place"; $0.gaits = true }.cost(4.51, 7.48),
    row("go") { $0.name = "去那一层"; $0.need = ON4; $0.route = "maybe"; $0.gaits = true }.cost(0, 0.02), // on，可再给 x
    row("sneak") { $0.aims = ["lurk"]; $0.name = "潜行"; $0.need = ON4; $0.target = "object"; $0.inNook = "walk"; $0.path = sneak }.cost(5.07, 12.85),
    running("trot").cost(7.94, 2.88),
    running("jog").cost(4.32, 2.7),
    running("zoom").cost(5.89, 2.3),
    row("leadOn") { $0.name = "领路"; $0.need = ON4; $0.target = "place"; $0.must = true; $0.path = leadOn }.cost(5.58, 6.88),
    row("dash") { $0.aims = ["romp"]; $0.name = "疯跑"; $0.need = ON4; $0.flow = true; $0.legs = true }.cost(5.89, 2.3), // route: [{ on 面 } | { x } | { wall x }, …]
    row("leave") { $0.aims = ["shoo"]; $0.name = "转身走开"; $0.need = ON4; $0.roomy = true; $0.ground = true; $0.path = leave }.cost(5.48, 5.22),
    row("outing") { $0.name = "出去转转"; $0.need = ON4; $0.roomy = true; $0.ground = true; $0.away = true; $0.path = outing }.cost(15.46, 24.68),
    row("jump") { $0.name = "跳箱子"; $0.need = ON4; $0.route = "nook" }.cost(5.58, 2.78),
    act("balk", "蹲好又没跳", ON4, 2.8, 1.2, 1.9, { p, q, _ in p.balk(q.toward); p.moveTill = p.t }) { $0.aims = ["dare"] }.cost(1.18, 3.15),
    act("probe", "试探", ON4, 1.95, 0.65, 1.35, { p, _, _ in p.inspect() }) { $0.aims = ["smell"]; fixed(&$0) }.cost(0.11, 1.95),
] }
/// 看、闻、听
private func rows3() -> [Row] { [
    row("observe") { $0.aims = ["look"]; $0.name = "张望"; $0.need = ["stand", "lie", "sleep"]; $0.play = ["stand": { $0.pause("张望") }, "lie": { $0.peek() }, "sleep": { $0.peek() }]; $0.sit = "around" }.cost(0.03, 2.7),
    row("inspect") { $0.aims = ["smell"]; $0.name = "嗅闻"; $0.need = ON4; $0.route = "maybe"; $0.play = ["stand": { $0.pause("嗅闻") }]; $0.end = "嗅闻"; $0.atNook = { $0.inspect() }; $0.target = "object" }.cost(0.23, 2.2),
    act("around", "张望", ["sit", "lie", "loaf", "stand"], 2.7, 0.2, 2.2, { p, _, _ in p.around() }) { $0.aims = ["look", "idle"] }.cost(0.03, 2.7),
    act("glimpse", "四处看一眼", ANY, 1.8, 0.1, 1.45, { p, _, _ in p.glimpse() }) { $0.aims = ["look", "idle"]; live(&$0) }.cost(0.03, 1.8),
    act("watch", "盯着它", ANY, 2.4, 0.1, 1.9, { p, q, _ in p.track(q) }) { $0.aims = ["follow", "look"]; live(&$0) }.cost(0.1, 2.4),
    act("stare", "盯着一处", ANY, 2.8, 0.3, 2.3, { p, _, _ in p.stare() }) { $0.aims = ["follow", "look"]; live(&$0) }.cost(0.01, 2.8),
    act("lookYou", "看着你", ANY, 2.6, 0.14, 2.1, { p, _, _ in p.lookYou() }) { live(&$0); $0.other = "watch" }.cost(0.03, 2.6),
    actOver("slowBlink", "慢慢眨眼", ANY, 4.1, 0.5, 3.6, { p, _, T in p.slowBlink(T) }) { $0.aims = ["greet", "idle", "pleased"]; over(&$0) }.cost(0.03, 4.1),
    act("askLook", "盯着你，往那边甩头", ANY, 3.7, 0.2, 3.1, { p, q, _ in p.askLook(q) }) { live(&$0); $0.target = "object" }.cost(0.07, 3.7),
    act("peek", "探头", ANY, 3.45, 0.56, 2.7, { p, q, _ in if ["lie", "loaf"].contains(p.goal.pose) { p.rimPeek(q) } else { p.peekOut() } }) { live(&$0) }.cost(0.19, 3.3),
    act("duck", "缩下去只露眼睛", LOW, 3.65, 0.36, 2.5, { p, q, _ in p.duck(q) }).cost(0.01, 3.65),
    act("lookDown", "往下看", ["stand", "lie", "loaf"], 2.6, 0.5, 2, { p, q, _ in p.lookDown(q) }).cost(0.28, 2.6),
    act("sniff", "低头闻", EVERY, 3, 0.6, 2.3, { p, _, _ in p.sniff() }) { $0.aims = ["smell"]; $0.target = "object"; $0.near = 300 }.cost(0.23, 3),
    act("nose", "伸脖子嗅", EVERY, 2.7, 0.6, 2.1, { p, q, _ in p.nose(q) }) { $0.aims = ["smell"]; hasty(&$0); $0.keeps = true; $0.near = 296; $0.can = Can(part: "mouth", d: [-60, 440], h: [0, 640], turn: 440, poses: ["sit": Span(d: [200, 390], h: [230, 450]), "lie": Span(d: [240, 365], h: [40, 230]), "loaf": Span(d: [240, 365], h: [40, 230])]) }.cost(0.08, 2.7),
    act("listen", "竖耳听", ["sit", "stand", "lie", "loaf"], 3.6, 0.16, 2.8, { p, q, _ in p.listen(q) }) { $0.aims = ["look", "idle"] }.cost(0.06, 3.6),
    act("windowWatch", "看窗外", SIT, 5.9, 0.55, 5, { p, q, _ in p.windowWatch(q) }).cost(0.02, 5.9),
    act("tailWatch", "盯尾巴", ["sit", "stand", "lie"], 3.7, 0.62, 2.9, { p, _, _ in p.tailWatch() }) { $0.aims = ["idle"] }.cost(0.03, 3.72),
    act("butterfly", "看蝴蝶", ["sit", "stand", "lie"], 8.1, 0.4, 7.4, { p, q, _ in p.butterfly(q.thing!) }) { $0.aims = ["follow"]; fixed(&$0); $0.needs = "butterfly"; $0.target = "object"; $0.roomy = true }.cost(0.59, 8.1),
    act("firefly", "看萤火虫", ["lie", "loaf", "sit"], 8.4, 0.4, 7.6, { p, q, _ in p.firefly(q.thing!) }) { $0.aims = ["follow"]; fixed(&$0); $0.needs = "firefly"; $0.target = "object" }.cost(0.03, 8.4),
] }
/// 玩
private func rows4() -> [Row] { [
    act("stalk", "压低盯住", ON4, 3, 0.6, 2.3, { p, q, _ in p.stalk(q) }) { $0.aims = ["lurk"]; $0.target = "object" }.cost(0.76, 3),
    act("ambush", "埋伏", ON4, 4, 0.6, 3.8, { p, q, _ in p.ambush(q) }) { $0.aims = ["lurk"]; $0.target = "object" }.cost(0.29, 4),
    act("playPounce", "扑球", ON4, 3.6, 1.42, 2.7, { p, q, _ in p.playPounce(q, q.k ?? 1) }) { $0.aims = ["pounce"]; fixed(&$0); $0.target = "object"; $0.lock = [[1.48, 2.3]]; $0.needs = "ball"; $0.leaps = true; $0.reach = POUNCE.dist; $0.spot = 800; $0.roomy = true }.cost(4.8, 3.62),
    act("playSit", "坐着拨球", SIT, 4.4, 1.58, 2.8, { p, q, _ in p.playSit(q.thing!.x) }) { $0.aims = ["toy", "poke"]; fixed(&$0); $0.target = "object"; $0.lock = [[1.58, 1.78], [2.6, 2.8]]; $0.needs = "ball"; $0.reach = [326, 430]; $0.spot = 366; $0.roomy = true }.cost(1.09, 4.4),
    act("kickBall", "抱球蹬腿", LIE, 5.6, 1, 3.76, { p, q, _ in p.kickBall(q.thing!.x) }) { $0.aims = ["toy"]; fixed(&$0); $0.target = "object"; $0.lock = [[1, 1.8]]; $0.needs = "ball"; $0.reach = [270, 340]; $0.spot = 302; $0.early = 0.5; $0.roomy = true }.cost(0.47, 5.6), // 身子还没趴实，爪子就抬起来了
    act("bat", "拨一下", ON4, 1.6, 0.24, 0.48, { p, q, _ in p.bat(q) }) { $0.aims = ["toy", "poke"]; fixed(&$0); $0.target = "object"; $0.near = 370; $0.ball = true; $0.lock = [[0.24, 0.48]]; $0.hand = { q in (q.d ?? 0) > 0 && (q.d ?? 0) < 320 || or(q.aside, 0) > 60 ? "batHook" : "bat" } }.cost(0.5, 1.6), // 贴得近、偏在身侧就侧过来勾
    act("batHook", "侧身一勾", ON4, 1.6, 0.24, 0.5, { p, q, _ in p.bat(q, true) }) { $0.aims = ["toy", "poke"]; fixed(&$0); $0.target = "object"; $0.near = 370; $0.ball = true; $0.lock = [[0.24, 0.5]] }.cost(0.52, 1.6),
    act("swat", "拍它", EVERY, 1.4, 0.24, 0.8, { p, q, _ in p.swat(q) }) { hasty(&$0); $0.tells = true; $0.near = 335; $0.can = Can(part: "paw", d: [-20, 380], h: [0, 400], turn: 540, poses: ["sit": Span(d: [190, 340], h: [100, 420]), "lie": Span(d: [230, 385], h: [0, 280]), "loaf": Span(d: [230, 385], h: [0, 280])]) }.cost(0.43, 1.4),
    act("touchPaw", "伸爪碰碰", EVERY, 2.2, 0.5, 1.2, { p, q, _ in p.touchPaw(q) }) { $0.aims = ["toy", "poke"]; $0.target = "object"; $0.near = 260; $0.can = Can(part: "paw", d: [220, 285], h: [20, 100]) }.cost(0.38, 2.2),
    act("knead", "踩奶", LIE, 6.6, 0.5, 6.1, { p, q, _ in p.knead(q) }) { fixed(&$0) }.cost(0.61, 6.6), // hold 踩几秒
    act("reachUp", "立起来够", SIT, 2.6, 0.5, 1.6, { p, _, _ in p.reachUp() }) { $0.aims = ["dare"] }.cost(1.18, 2.6),
    act("dig", "往里掏", ON4, 3.4, 0.5, 2.7, { p, q, _ in p.dig(q) }) { $0.target = "object"; $0.near = 340 }.cost(1.3, 3.4),
    act("claw", "磨爪", ON4, 4.14, 0.7, 3.3, { p, q, _ in p.rake(q, "claw") }) { $0.target = "object"; $0.near = 268 }.cost(2.83, 4.15),
    act("pawDoor", "扒门", ON4, 3.37, 0.7, 2.47, { p, q, _ in p.rake(q, "door") }) { $0.target = "object"; $0.near = 268 }.cost(2.18, 3.38),
    act("dabDown", "伸爪捞下面", ["stand", "lie"], 2.3, 0.5, 1.6, { p, q, _ in p.dabDown(q) }) { $0.aims = ["toy"] }.cost(0.61, 2.3),
] }
/// 吃、要
private func rows5() -> [Row] { [
    actOver("meow", "叫", ANY, 1.2, 0.05, 1.1, { p, q, T in p.cry(T, q) }) { $0.aims = ["greet"]; over(&$0) }.cost(0.01, 2.23),
    actOver("chatter", "牙齿打颤", ANY, 4, 0.3, 3.9, { p, q, T in p.chatter(T, q) }) { over(&$0); $0.target = "object" }.cost(0.01, 4), // hold 几秒
    act("beg", "立起来扒", ON4, 4.06, 0.5, 3.16, { p, q, _ in p.beg(q) }) { hasty(&$0); $0.low = "pawAt"; $0.near = 306; $0.can = Can(part: "paw", d: [-230, 430], h: [430, 700], turn: 430) }.cost(3.78, 4.07),
    act("pawGlass", "扑到你身上", ON4, 2.96, 0.5, 2.06, { p, q, _ in p.cry(p.t + 0.5 / (p.mod?.v ?? 1), q.with { $0.style = "many" }); p.beg(q.with { $0.at = nil; $0.hold = or(q.hold, 1.5); $0.loom = 1 }) }) { $0.enter = 0.5 }.cost(3.56, 2.97), // 屏幕是块玻璃：两只爪子趴上来扒，张嘴叫
    act("treatPounce", "蹿起来抱", ["stand", "sit"], 2.1, 0.3, 0.75, { p, q, _ in p.spring(q) }) { hasty(&$0); $0.hugs = true; $0.tells = true; $0.low = "pawAt"; $0.near = 400; $0.can = Can(part: "paw", d: [-20, 540], h: [430, 760], turn: 540) }.cost(4.43, 2.1),
    act("catchFly", "扑飞虫", ON4, 2.64, 0.3, 0.8, { p, q, _ in p.clap(q) }) { hasty(&$0); $0.hugs = true; $0.tells = true; $0.sure = true; $0.low = "pawAt"; $0.near = 300; $0.can = Can(part: "paw", d: [60, 420], h: [300, 760], turn: 420) }.cost(2.25, 2.65), // 高过 560 的蹿起来合
    act("fidget", "急得坐不住", ON4, 4.6, 0.1, 4.3, { p, q, _ in p.antsy(q) }) { $0.target = "object" }.cost(3.28, 4.3),
    act("lickTreat", "舔", ["stand", "sit"], 5.74, 0.46, 4.24, { p, q, _ in p.lickTreat(q) }) { hasty(&$0); $0.tells = true; $0.keeps = true; $0.near = 296; $0.can = Can(part: "mouth", d: [-60, 440], h: [0, 640], turn: 440, poses: ["sit": Span(d: [200, 390], h: [230, 450])]) }.cost(0.17, 5.75),
    act("drink", "喝水", ON4, 6.9, 0.62, 5.4, { p, q, _ in p.drink(q) }) { $0.target = "object"; $0.tells = true; $0.keeps = true; $0.ground = true; $0.near = 330; $0.can = Can(part: "mouth", d: [-60, 440], h: [0, 120], turn: 440) }.cost(0.51, 6.18), // 东西带 top 的，喝沿口那里
    act("crunch", "抢着吃", ["stand", "sit"], 1.2, 0.05, 0.8, { p, q, _ in p.crunch(q) }) { hasty(&$0); $0.tells = true; $0.near = 300; $0.can = Can(part: "mouth", d: [-45, 390], h: [0, 640], turn: 390, poses: ["sit": Span(d: [-45, 390], h: [0, 440])]) }.cost(0.1, 1.2),
    act("fetch", "叼过去", ON4, 8, 0.3, 6, { p, q, _ in p.fetch(q) }) { $0.target = "object"; $0.tells = true; $0.holds = 44; $0.near = 300; $0.can = Can(part: "mouth", d: [-45, 390], h: [0, 120], turn: 390) }.cost(2.14, 4.7), // x 叼到哪；holds 嘴叼得住多大的（半径）
    act("propped", "搭着沿站着看", ON4, 4.5, 0.7, 3.5, { p, q, _ in p.propped(q) }) { $0.aims = ["look", "dare"]; fixed(&$0); $0.edge = [150, 480]; $0.near = 270; $0.can = Can(part: "paw", d: [150, 420], h: [150, 480]) }.cost(1.2, 4.5),
    act("edgePaw", "搭着沿拨", ON4, 1.95, 0.5, 1.24, { p, q, _ in p.pawOver(q) }) { hasty(&$0); $0.tells = true; $0.edge = LIP; $0.near = 405; $0.can = Can(part: "paw", d: [-20, 540], h: [LIP[0] + 5, LIP[1] + 90], turn: 540) }.cost(1.6, 1.95),
    act("pawAt", "抬爪够", ON4, 2.69, 0.3, 1.98, { p, q, _ in p.pawOver(q.with { $0.lip = nil }) }) { hasty(&$0); $0.low = "swat"; $0.tells = true; $0.near = 405; $0.can = Can(part: "paw", d: [-20, 540], h: [60, 430], turn: 540) }.cost(1.2, 2.7),
] }
/// 收拾自己
private func rows6() -> [Row] { [
    row("wash") { $0.aims = ["groom"]; $0.name = "洗脸"; $0.hand = { $0.last == "washNear" ? "washFar" : "washNear" } }.cost(1.37, 6.33), // 两只爪轮着洗
    act("washNear", "洗脸（近侧爪）", SIT, 6.32, 0.5, 4.82, { p, _, _ in p.wash("n") }) { fixed(&$0) }.cost(0.9, 6.33),
    act("washFar", "洗脸（远侧爪）", SIT, 6.78, 0.5, 5.28, { p, _, _ in p.wash("f") }) { fixed(&$0) }.cost(0.99, 6.78),
    act("lickPaw", "舔爪子", SIT, 5.2, 0.5, 4.5, { p, _, _ in p.lickPaw() }) { $0.aims = ["groom", "idle"] }.cost(0.42, 5.18),
    act("lickSide", "舔身侧", SIT, 6.02, 0.7, 5.02, { p, _, _ in p.lickSide() }) { $0.aims = ["groom"]; fixed(&$0) }.cost(0.34, 6.03),
    act("lickLeg", "舔大腿", SIT, 5.22, 0.7, 4.42, { p, _, _ in p.lickLeg() }) { $0.aims = ["groom"]; fixed(&$0) }.cost(0.24, 5.23),
    act("scratch", "挠耳朵", SIT, 2.46, 0.58, 1.56, { p, _, _ in p.scratch() }) { $0.aims = ["groom"]; fixed(&$0) }.cost(0.05, 2.47),
    act("shake", "抖毛", ON4, 1.25, 0.2, 1, { p, _, _ in p.shake() }) { $0.aims = ["limber"] }.cost(0.3, 1.25),
    actOver("sneeze", "打喷嚏", ANY, 1.4, 0.5, 0.7, { p, _, T in p.sneeze(T) }) { $0.aims = ["savor"]; over(&$0) }.cost(0, 1.4),
    actOver("flehmen", "闻愣了", ANY, 2.3, 0.3, 1.5, { p, _, T in p.flehmen(T) }) { $0.aims = ["savor"]; over(&$0) }.cost(0.02, 2.3),
    act("chaseTail", "追尾巴", ON4, 6.2, 0.8, 5, { p, _, _ in p.chaseTail() }) { $0.aims = ["romp"]; $0.ground = true; $0.roomy = true; $0.enter = 0.5; $0.to = "sit" }.cost(10.84, 6.67),
    act("yawn", "打哈欠", ["sit", "lie", "loaf", "stand"], 2.5, 0.3, 1.6, { p, _, _ in p.yawnAct() }) { $0.aims = ["limber", "idle"] }.cost(0.01, 2.5),
    row("stretch") { $0.aims = ["limber"]; $0.name = "伸懒腰"; $0.need = ON4; $0.play = ["stand": { $0.stretch() }]; $0.roomy = true }.cost(0.98, 3.82),
    act("foreStretch", "伸前身", ON4, 3.8, 0.4, 2.6, { p, _, _ in p.foreStretch() }) { $0.aims = ["limber"]; fixed(&$0); $0.roomy = true }.cost(0.8, 3.8),
    act("legStretch", "伸后腿", ON4, 2.6, 0.36, 1.75, { p, _, _ in p.legStretch() }) { $0.aims = ["limber"]; fixed(&$0); $0.roomy = true }.cost(0.53, 2.6),
    act("roll", "翻个身", LIE, 4.2, 0.2, 2.55, { p, _, _ in p.rollOver() }) { $0.aims = ["romp"] }.cost(0.02, 4.2),
    act("resettle", "转半圈换个方向趴", LOW, 4.8, 0.5, 3.7, { p, _, _ in p.resettle() }).cost(3.33, 4.93),
] }
/// 搭在台沿上
private func rows7() -> [Row] { [
    overhang("chinEdge", "下巴搭在沿上", "brim", 1) { $0.aims = ["rest"] }.cost(1.36, 4.82),
    overhang("peekOut", "从沿上探头看你", "brim", 3.85) { $0.phase = [1.15, 2.75]; $0.run = { p, q, _ in p.peerDown(q); return nil } }.cost(1.39, 8.67), // hold 看多久
    overhang("pawsDown", "前爪垂在沿外", "dangle", 1) { $0.aims = ["rest"] }.cost(0.92, 3.93),
    overhang("sideHang", "侧躺着垂下后腿", "sprawl", 4) { $0.aims = ["rest"] }.cost(1.64, 4.42),
    overhang("blanket", "像毯子一样搭着", "blanket", 3) { $0.aims = ["rest"] }.cost(1.36, 4.23),
    overhang("sploot", "后腿往后撇着趴平", "sploot", 2) { $0.aims = ["rest"]; $0.lip = false }.cost(1.2, 4),
    overhang("lounge", "侧躺着拉长露肚皮", "lounge", 2) { $0.aims = ["rest"]; $0.lip = false }.cost(1.4, 4),
    dozing("chinEdge", "下巴搭在沿上", "brim"), dozing("pawsDown", "前爪垂在沿外", "dangle"), dozing("sideHang", "侧躺着垂下后腿", "sprawl"), dozing("blanket", "像毯子一样搭着", "blanket"), dozing("sploot", "后腿往后撇着", "sploot"), dozing("lounge", "侧躺着拉长露肚皮", "lounge"),
    act("nodOff", "就着这样睡着", ANY, 1.5, 0.3, 1.3, { p, _, _ in p.go(p.bed() ? POSE[p.goal.pose].nap ?? p.goal.pose : "sleep") }).cost(0.61, 1.5), // 趴在台边时说睡，就是它
] }
/// 对你
private func rows8() -> [Row] { [
    row("acknowledge") { $0.name = "应一声"; $0.calls = true },
    row("glance") { $0.name = "瞥一眼"; $0.calls = true; $0.call = "glance" },
    act("hail", "叫它", ANY, 2.8, 0.34, 1.75, { p, _, _ in p.hail(p.t) }) { $0.aims = ["greet"]; live(&$0) }.cost(0.72, 2.8),
    act("pet", "摸头", ANY, 3, 0.14, 2.3, { p, q, _ in p.pet(p.t, q.side == p.dir ? 0 : 1) }) { $0.aims = ["petted"]; reply(&$0) }.cost(0.19, 3),
    act("annoyed", "烦了", ANY, 3.6, 0.16, 2.9, { p, q, _ in p.annoyed(p.t, q) }) { reply(&$0) }.cost(0.01, 3.6),
    act("warm", "热情", ANY, 3.3, 0.15, 2.5, { p, q, _ in p.warm(p.t, q) }) { $0.aims = ["greet", "nuzzle"]; reply(&$0) }.cost(0.25, 3.3),
    act("playful", "想玩", ANY, 3, 0.2, 2.2, { p, q, _ in p.playful(p.t, q) }) { $0.aims = ["lurk", "romp", "poke"]; reply(&$0); $0.target = "object" }.cost(1.28, 3),
    act("belly", "撒娇", LIE, 5.7, 0.28, 4.1, { p, q, _ in p.belly() }) { $0.reply = true }.cost(0.04, 5.7),
    act("cheek", "用脸蹭", ["stand", "sit", "lie"], 3, 0.4, 2.3, { p, _, _ in p.cheek() }) { $0.aims = ["rub", "savor"]; $0.target = "object"; $0.near = 290 }.cost(0.16, 3),
    act("headButt", "额头顶一下，蹭过去", ON4, 2.6, 0.5, 2, { p, q, _ in p.headButt(q) }) { $0.aims = ["rub"]; $0.target = "object"; $0.near = 480; $0.can = Can(part: "head", d: [425, 535], h: [0, 900]) }.cost(0.13, 2.6), // 不给东西就是顶屏幕外的你
    act("leanIn", "往手上靠", ANY, 3, 0.12, 2.3, { p, q, _ in p.leanIn(q) }) { $0.aims = ["nuzzle"]; reply(&$0) }.cost(0.12, 3),
    act("itch", "皮肤抽一下，看着手", ANY, 2.6, 0.15, 1.75, { p, q, _ in p.itch(q) }) { $0.aims = ["irked"]; reply(&$0) }.cost(0.04, 2.6),
    act("twistAway", "躲开", ANY, 1.5, 0.09, 0.8, { p, q, _ in p.twistAway(q) }) { $0.aims = ["shoo"]; reply(&$0) }.cost(0.19, 1.5),
    act("clench", "绷紧", ON4, 2.3, 0.2, 1, { p, q, _ in p.clench(q) }) { fixed(&$0) }.cost(0.6, 2.3), // 跟着他收、放：hold 绷几秒
    act("restWith", "趴着陪你", LOW, 6, 0.6, 5.6, { p, q, _ in p.restWith(q) }) { fixed(&$0) }.cost(0.05, 6), // hold 陪几秒
    act("wellDone", "做得好", ANY, 4, 0.5, 1.4, { p, _, _ in p.wellDone() }) { fixed(&$0); $0.to = "side" }.cost(0.5, 4), // 一起练完了
    act("archBack", "拱背炸毛", ON4, 4.3, 0.34, 3.2, { p, q, _ in p.archBack(q) }) { fixed(&$0) }.cost(1.15, 4.32),
    act("lifted", "被提起来", ANY, 3, 0.3, 3, { p, _, _ in p.lifted() }) { fixed(&$0); reply(&$0); $0.flow = true; $0.limp = true; $0.aims = ["lifted"] }.cost(0.1, 3), // 捏着后颈提着，身子离地；一圈接一圈，直到放下来
    act("setDown", "放下来", ANY, 1.87, 0.3, 0.8, { p, _, _ in p.setDown() }) { fixed(&$0); reply(&$0); $0.aims = ["setDown"] }.cost(0.3, 1.87),
    act("startle", "吓一跳", ANY, 1.3, 0.1, 0.75, { p, q, _ in p.startle(q) }) { fixed(&$0); $0.reply = true; $0.flow = true; $0.target = "object" }.cost(1.64, 1.23), // 往目标的反方向弹开一步；side 只说声音在哪边
    act("huddle", "缩成一团", LIE, 4.3, 0.3, 3.4, { p, q, _ in p.huddle(q) }) { $0.early = 0.6 }.cost(0.01, 4.3), // 趴到一半就接着往下伏，中间不停
    actOver("easy", "随和", ANY, 2.6, 0.16, 1.9, { p, _, T in p.easy(T) }) { $0.aims = ["greet", "petted", "nuzzle", "pleased"]; over(&$0); $0.reply = true }.cost(0.01, 2.6),
    actOver("curt", "敷衍", ANY, 1.6, 0.1, 1.05, { p, q, T in p.curt(T, q) }) { $0.aims = ["irked"]; over(&$0); $0.reply = true }.cost(0.01, 1.6),
    actOver("deaf", "装没听见", ANY, 1.8, 0.1, 1.15, { p, q, T in p.deaf(T, q) }) { $0.aims = ["irked"]; over(&$0); $0.reply = true }.cost(0.01, 1.8),
    actOver("busy", "忙着呢", ANY, 1.4, 0.1, 0.75, { p, _, T in p.busy(T) }) { $0.aims = ["busy"]; over(&$0); $0.reply = true }.cost(0, 1.4),
] }
/// 心里的事
private func rows9() -> [Row] { [
    actOver("spark", "起念", ANY, 2.3, 0.28, 1.75, { p, q, T in p.spark(T, q) }) { $0.aims = ["spark"]; over(&$0) }.cost(0.01, 2.3),
    actOver("hesitate", "犹豫", ANY, 3, 0.3, 2.3, { p, q, T in p.hesitate(T, q) }) { $0.aims = ["hesitate"]; over(&$0) }.cost(0.29, 3),
    actOver("longing", "惦记", ANY, 4.5, 0.1, 3.9, { p, q, T in p.longing(T, q) }) { $0.aims = ["longing"]; over(&$0) }.cost(0.02, 4.5),
    actOver("rethink", "改主意", ANY, 2.7, 0.2, 2.1, { p, q, T in p.rethink(T, q) }) { $0.aims = ["rethink"]; over(&$0) }.cost(0.19, 2.7),
    actOver("content", "满足", ANY, 3.2, 0.3, 2.5, { p, _, T in p.content(T) }) { $0.aims = ["pleased"]; over(&$0) }.cost(0.05, 3.2),
    actOver("letdown", "失望", ANY, 3.4, 0.25, 2.6, { p, q, T in p.letdown(T, q) }) { $0.aims = ["letdown"]; over(&$0) }.cost(0.06, 3.4),
    actOver("daze", "发呆", ANY, 5, 0.8, 4.3, { p, _, T in p.daze(T) }) { $0.aims = ["idle"]; over(&$0) }.cost(0.02, 5),
] }
/// 电量
private func rows10() -> [Row] { [
    act("charging", "充电", SIT, 5.9, 1.1, 5.1, { p, q, _ in p.charging(q.thing!) }) { fixed(&$0); $0.needs = "cable"; $0.target = "object"; $0.roomy = true }.cost(0.32, 5.9),
    act("charged", "充满", ON4, 3.8, 0.2, 2.8, { p, _, _ in p.charged() }) { $0.roomy = true }.cost(0.67, 3.8),
    act("lowBattery", "低电", LIE, 6, 0.3, 4.8, { p, _, _ in p.lowBattery() }).cost(0.04, 6),
    act("empty", "没电", SIT, 4, 0.3, 3.6, { p, _, _ in p.empty() }) { fixed(&$0) }.cost(0.67, 4),
] }

private let ROWS: [Row] = rows0() + rows1() + rows2() + rows3() + rows4() + rows5() + rows6() + rows7() + rows8() + rows9() + rows10()
/// 名字，按表里的先后
let ACTION_NAMES: [String] = ROWS.map { $0.id }
let ACTIONS = Dictionary(uniqueKeysWithValues: ROWS.map { ($0.id, $0.a) })
