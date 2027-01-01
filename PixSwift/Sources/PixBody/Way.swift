// 房间里怎么走。站在哪个面、那边够不够得着、从哪起跳、落在哪、几跳过去，都在这里按数字算，再把算好的位置交给动画去跳。不认是什么家具，也不写死任何一层
//   links：从一个面到另一个面能从哪里起跳、落在哪里（同一头也不总在一个地方）；way：几跳连起来的走法；climb：照着跳过去
import Foundation
private let HASTE = 0.3 // 比这还不急就走
private let LEAPT = 255.0 // 从纸箱上面跳过去，起落点离箱壁多远
private let ZIP = 900.0 // 带着跑起跳时想要的速度
private let AWAY = 2.5 // 最后一跳背对着要去弄的东西：跳下去还得转身，看着也像不要它了，折算成几秒
/// 他的本事：easy 以内一跳就上，most 以内要扒着沿爬，再高上不去；down 一次最多往下跳多少。out～far、in：起落点离沿多远（沿外、沿里）；off：从前沿跳出去横着能走多远；front：站在台前往里往上跳，横着能走多远
private enum CAN { static let easy = 470.0, most = 700.0, down = 700.0, out = 345.0, far = 620.0, inn = 212.0, off = P2(170, 560), front = P2(150, 500) }
/// 比较几条走法时用：掉一次头几秒，每秒走多远
private struct Speed { let turn: Double, pace: Double }
private let WALK = Speed(turn: 2.2, pace: 200), RUN = Speed(turn: 0.7, pace: 800)

/// 一跳：side 从上面那个面的哪一头，0 是从前沿；a 起跳处，b 落处；hard 要不要扒；doubt 心里多没底；fit 起跳处能挪的范围
struct Hop { var from: String, to: String, side: Double, a: Double, b: Double, dir: Double, fit: P2? = nil, hard = false, doubt = 0.0 }
/// 扑过去落在哪：ask 直接交给动画，T 腾空多久
struct Vault { var ask: Ask, T: Double }

extension Life {
    func surf(_ id: String?) -> Deck { surfaces.first { $0.id == id } ?? surfaces[0] }
    private func isFloor(_ s: Deck) -> Bool { s.x1 - s.x0 > 1e5 }
    /// 那一刻站在哪个面上，是不是在箱子里
    public func onAt(_ t: Double) -> String { plan.placeAt(t).deck.id }
    public func inBoxAt(_ t: Double) -> Bool { plan.placeAt(t).nook != nil }
    /// 从 x 起左右能走到哪：不出房间，不出脚下的面，挡着钻得进去的东西就到它这一侧为止。已经站到了外头，就不往里拽
    func range(_ x: Double, _ s0: Deck? = nil) -> P2 {
        let s = s0 ?? plan.deck; var lo = space[0], hi = space[1]
        for (_, b) in dens(x) { let r = b.half + 365; if x < b.x { hi = min(hi, b.x - r) } else { lo = max(lo, b.x + r) } }
        return P2(max(min(lo, x), s.x0 + 190), min(max(hi, x), s.x1 - 190)) }
    /// 钻得进去的东西，近的在前（他在里面的那个就是第一个）
    func dens(_ x: Double) -> [(id: String, o: Thing)] { order.compactMap { k in let o = objects[k]!; return o.nook ? (k, o) : nil }.sorted { abs($0.1.x - x) < abs($1.1.x - x) } }
    /// 说了要哪个就是哪个
    func den(_ i: Intent?, _ x: Double? = nil) -> Nook? { if let k = i?.objectId, let o = objects[k], o.nook { return o.den(k) }; return dens(x ?? plan.at(.x, now)).first.map { $0.o.den($0.id) } }
    /// 从 x 到 X 的路上挡着的那一个。X 离它还不到 gap 就不算在另一边
    func between(_ x: Double, _ X: Double, _ gap: Double = 165) -> Nook? { dens(x).first { (x < $0.o.x) != (X < $0.o.x) && abs(X - $0.o.x) > $0.o.half + gap }.map { $0.o.den($0.id) } }
    /// 去 X 以前先把路走通：在里面就从那头出来，挡着的跳进去再从另一头跳出来。走着去、够东西、上台面都先过这里。真的绕了返回 true
    @discardableResult func cross(_ X: Double) -> Bool {
        let p = plan, n = p.jumps.count; if let k = p.nook { leave(X > k.x ? 1 : -1) }
        while let b = between(p.tr.x.end, X) { toBox(b, true); jumpOut(b) }
        fence(); return p.jumps.count > n }
    /// 带着东西去 X：不在脚下这个面上就先跳下去，挡着的绕过去
    func haul(_ X: Double) { let p = plan, s = p.deck; climb(X < s.x0 || X > s.x1 ? way(surfaces[0].id, p.tr.x.end, X) ?? [] : []); cross(X) }
    func leave(_ s: Double) { let p = plan; if cos(p.tr.yawC.end) * s < 0.8 { p.pivot(-s) }; jumpOut(den(nil, p.nook!.x)!) }
    /// 要动画排动作之前，告诉它这一段最远能走到哪
    func fence(_ x: Double? = nil, _ s: Deck? = nil) { let r = range(x ?? plan.tr.x.end, s); plan.room = [r[0], r[1]]; plan.wall = [space[0], space[1]] }
    /// 施展不开：在箱里，或站的面很窄
    func cramped(_ t: Double) -> Bool { let s = plan.placeAt(t).deck; return inBoxAt(t) || s.x1 - s.x0 - 380 < TIGHT }
    /// 那个面的前沿比脚下高多少（按画面上的高低算，纵深也算进去）。没有那个面、就站在上面，都没有沿
    func lipOf(_ id: String?) -> Lip? { let m = plan.deck; if let id, let o = objects[id], o.nook { return isFloor(m) ? Lip(h: o.H, x0: o.x - o.half, x1: o.x + o.half) : nil }; guard let s = surfaces.first(where: { $0.id == id }), s.id != m.id else { return nil }; return Lip(h: s.y - m.y - K * (s.z - m.z), x0: s.x0, x1: s.x1) }
    /// 没说搭哪道沿：指的那样东西自己的沿，没指就是跟前最近的一道。at 搭在沿上哪里
    private func ledge(_ i: Intent, _ a: Action, _ e: [Double], _ x: Double) -> (id: String, at: Double)? {
        let o = thing(i.objectId), ids = surfaces.filter { s in o.map { $0.top == s.y && $0.x > s.x0 && $0.x < s.x1 } ?? true }.map(\.id) + dens(x).map(\.id).filter { o == nil || $0 == i.objectId }
        return ids.compactMap { k in lipOf(k).flatMap { l in l.h < e[0] || l.h > e[1] ? nil : (k, clamp(x + plan.dir * a.near!, l.x0 + 40, l.x1 - 40)) } }.filter { o != nil || abs($0.1 - x) < 700 }.min { abs($0.1 - x) < abs($1.1 - x) } }
    /// 在箱里朝 s，东西在后半边：退到头也够不着，得掉个头
    func astern(_ b: Nook, _ s: Double, _ at: Double) -> Bool { s * (at - b.x) < -60 }
    /// 跳进去落在哪：要弄里面的东西，就落在嘴刚好够着它的地方，不踩在它头上；没有、或反正要掉头，就在正中
    private func inside(_ b: Nook, _ s: Double, _ at: Double?) -> Double { b.x + s * (at.flatMap { astern(b, s, $0) ? nil : clamp(s * ($0 - b.x) - 290, 230 - b.half, -26) } ?? -26) }
    /// 到它跟前。hop 接着跳进去：急的话一路跑过来，不停，带着速度直接跳
    func toBox(_ b: Nook, _ hop: Bool, _ at: Double? = nil) {
        let p = plan, s: Double = p.tr.x.end < b.x ? 1 : -1, X = b.x - s * (b.half + 365)
        if hop && urge() != 0 {
            if p.dir != s { p.wheel(0.6, 0.45) }
            if p.sprint(X, 0) { let hot = p.hot; p.hot = nil; var o = Ask(); o.x = inside(b, s, at); o.z = p.deck.z; o.nook = b; o.cross = true; o.deck = p.deck; o.clear = 190; o.hot = hot; p.fly(o); return } }
        if !hie(X, 26, s) { var o = Ask(); o.name = "走近纸箱"; o.events = 2; p.arrive(X, 26, s, o) }
        if hop { jumpIn(b, at) } }
    func jumpIn(_ b: Nook, _ at: Double? = nil) { let p = plan; var o = Ask(); o.x = inside(b, p.dir, at); o.z = p.deck.z; o.nook = b; o.cross = true; o.clear = 145; o.wait = 1 - 0.4 * urge(); p.leap(o) }
    func jumpOut(_ b: Nook) { let p = plan; var o = Ask(); o.x = b.x + p.dir * (b.half + 365); o.cross = true; o.clear = 145; o.wait = 1 - 0.4 * urge(); p.leap(o) } // 面朝哪边就从哪边出去
    /// 这一行要的地方有没有：要去的地方、要搭的沿。没有就返回原因
    func barred(_ a: Action, _ i: Intent) -> String? {
        if a.legs { return astray(i.route) }
        if a.holds != nil && i.x == nil || a.must && aimX(i) == nil { return "invalid-x" }
        if let m = a.holds, let r = thing(i.objectId)?.r, r > m { return "cant-hold" }
        if let to = a.to, POSE[to].bed { let s = surf(deckOf(i)); if isFloor(s) { if a.lip { return "no-edge" } } else if !plan.bedFits(s, to) { return "no-room" } }
        if a.edge == nil && !a.away { return nil }
        let x = plan.at(.x, now), q = ask(i), at = q.at, r = range(a.edge != nil && at != nil ? at! : x), lo = r[0], hi = r[1] // 沿在哪边就按哪边算，绕得过去
        if let e = a.edge {
            if q.on == nil, let k = ledge(i, a, e, x) { i.on = k.id; i.bx = k.at; return nil }
            if !surfaces.contains(where: { $0.id == q.on }) { return "unknown-surface" }
            guard let lip = lipOf(q.on), lip.h >= e[0], lip.h <= e[1] else { return "out-of-reach" }
            if let at, at < lip.x0 || at > lip.x1 || max(at - hi, lo - at) > 450 { return "out-of-reach" }; return nil }
        // 走到画面外：给了 x 就去那，不然去近的一头
        let ways = [X0 - 420 - 760, X1 + 420 + 760].filter { $0 >= lo - 1 && $0 <= hi + 1 }; if i.back == nil { i.back = x }
        if let to = i.x { i.to = clamp(toWorld(to), lo, hi) } else { i.to = ways.count > 1 && abs(ways[1] - x) < abs(ways[0] - x) ? ways[1] : ways.first }
        return i.to == nil ? "no-room" : nil }
    /// 有多急（0～1，大脑给的 hurry）。HASTE 以下和平常一样走；再急就跑，越急、越远越快
    func urge() -> Double { how.hurry >= HASTE ? how.hurry : 0 }
    func gaitTo(_ D: Double) -> String? { let u = urge() * D; return u == 0 || D < GAITS["jog"]!.min + 5 ? nil : u > 600 ? "zoom" : "jog" }
    /// 赶过去：该跑就跑到 X 再朝 face。不急、太近、说了要怎么走，返回 false，由叫的人照常走。地面上要绕、说了停在多靠里的，也照常走
    func hie(_ X: Double, _ z: Double, _ face: Double? = nil, _ pace: String? = nil) -> Bool {
        let p = plan; if let turns, onFloor, depth != nil || !turns(foot, P2(X, z)).isEmpty { return false }
        guard pace == nil, let g = gaitTo(abs(X - (p.navAt(p.t).v >= 2 ? p.at(.x, p.t) : p.tr.x.end))) else { return false }
        var o = Ask(); o.z = z; o.face = face; p.runTo(g, X, o); return true }
    private var onFloor: Bool { isFloor(plan.deck) && plan.nook == nil }
    private var foot: P2 { let q = plan.navAt(plan.t); return P2(q.x, q.z) }
    /// 走着去的每一段，中间要拐的点补上。只管地面，台面上、箱子里照旧
    func bend(_ goals: [Ask]) -> [Ask] {
        guard let turns, onFloor else { return goals }; var a = foot, all: [Ask] = []
        for g in goals { guard let x = g.x else { all.append(g); continue }
            var end = g; end.z = depth ?? g.z ?? max(-20, min(40, a[1])); let b = P2(x, end.z!)
            for q in turns(a, b) { var o = Ask(); o.x = q[0]; o.z = q[1]; o.via = true; all.append(o) }
            all.append(end); a = b }
        return all }

    /// 从面 s 到面 t 的跳法。已经站在够得着的地方（x）就从那儿跳；不然在够得着的范围里挑一处，每次不同，同一刻问几遍答案一样。高差大的才怕，胆小的更怕（dare 0～1）。站的地方比台面靠前（在爬架前方）时还能往里往上跳，side 是 0，两个朝向各一种
    func links(_ s: Deck, _ t: Deck, _ x: Double, _ goal: Double?, _ face: Double) -> [Hop] {
        let up = t.y > s.y, brave = 1 - max(dare ?? 0.5, urge()), lo = up ? s : t, hi = up ? t : s, dy = hi.y - lo.y, front = lo.z - hi.z > 80; var list: [Hop] = []
        func fear(_ big: Double, _ small: Double) -> Double { (abs(t.y - s.y) > CAN.easy ? big : small) * (brave * brave) }
        if dy > (up ? CAN.most : CAN.down) { return list }
        for side in [-1.0, 1.0] {
            let e = side < 0 ? hi.x0 : hi.x1, U = e - side * CAN.inn, r0 = (max(space[0], lo.x0 + 185) - e) * side, r1 = (min(space[1], lo.x1 - 185) - e) * side
            let n0 = max(CAN.out, min(r0, r1)), n1 = min(CAN.far, max(r0, r1)), here = (x - e) * side
            let dice = abs(sin(x * 12.9 + Double(plan.jumps.count) * 7.7 + Double(plan.seed % 97)) * 43758.5).truncatingRemainder(dividingBy: 1) * (1 - urge()) // 急就不挑地方
            if n1 < n0 - 1 { continue }
            let near = here < n0 ? n0 + 90 * dice : here > n1 ? n1 - 180 * dice : here, far = max(n0, n1), L = e + side * (up ? clamp(near, n0, far) : lerp(n0, far, 0.85 * dice)) // 就近：太近只退到够得着，远的走到够得着就跳
            let a = min(L, U) - 150, b = max(L, U) + 150
            if surfaces.contains(where: { q in if q.id == s.id || q.id == t.id || front && q.y > hi.y { return false }; return abs(q.z - hi.z) < 80 && q.y > lo.y && q.y < hi.y + 600 && q.x1 > a && q.x0 < b }) { continue } // 头顶上有别的台面挡着；他在台子前面时，更高的在头顶后方，不算
            list.append(Hop(from: s.id, to: t.id, side: side, a: up ? L : U, b: up ? U : L, dir: up ? -side : side, hard: up && dy > CAN.easy, doubt: fear(10, 0))) }
        if front && !up { // 下面那层更靠前：从前沿直接跳出去，朝要去的那边落
            let l = max(lo.x0 + 185, space[0]), r = min(lo.x1 - 185, space[1])
            for dir in goal == nil ? [plan.dir] : [1.0, -1.0] {
                let g = goal ?? x + dir * 260, X = clamp(face != 0 ? g - dir * max(CAN.off[0], dir * (g - x)) : x, hi.x0 + 190, hi.x1 - 190), b = clamp(X + dir * clamp(dir * (g - X), CAN.off[0], CAN.off[1]), l, r) // 要朝着它又太近、在身后，就先往后挪几步再跳
                if (b - X) * dir > 120 { list.append(Hop(from: s.id, to: t.id, side: 0, a: X, b: b, dir: dir, doubt: fear(10, 1))) } } }
        if front && up && !ends { // 带着跑只从两头上
            for dir in [1.0, -1.0] {
                let l = hi.x0 + CAN.inn, r = hi.x1 - CAN.inn, n = CAN.front[0], f = CAN.front[1]
                let f0 = max(dir > 0 ? l - f : l + n, lo.x0 + 185, space[0]), f1 = min(dir > 0 ? r - n : r + f, lo.x1 - 185, space[1]), a = clamp(x, f0, f1)
                if f1 >= f0 { list.append(Hop(from: s.id, to: t.id, side: 0, a: a, b: clamp(a + dir * n, l, r), dir: dir, fit: P2(f0, f1), doubt: fear(28, 3))) } } }
        return list }
    /// 从现在站的地方到面 id 的走法。走得少、少掉头、跳得轻松的优先；没有就是 nil。goal 是到了那层要去哪，最后一跳往那边落；face 是要弄的东西在哪边，最后一跳朝着它，0 是不讲究。上一跳的落处还有余地时，直接落在下一跳的起跳处
    func way(_ id: String?, _ x: Double? = nil, _ goal: Double? = nil, _ face: Double = 0) -> [Hop]? {
        struct Node { var at: String, x: Double, dir: Double, cost: Double, hops: [Hop] }
        struct Key: Hashable { var at: String, side: Double, dir: Double }
        if !surfaces.contains(where: { $0.id == id }) { return nil }
        let how = urge() != 0 ? RUN : WALK; var best: Set<Key> = [], open = [Node(at: plan.deck.id, x: x ?? plan.tr.x.end, dir: plan.dir, cost: 0, hops: [])]
        while !open.isEmpty {
            var m = 0; for i in open.indices where open[i].cost < open[m].cost { m = i } // 一样省的，先想到的优先
            let q = open.remove(at: m), last = q.hops.last; if q.at == id { return q.hops }
            if !best.insert(Key(at: q.at, side: last?.side ?? 0, dir: q.dir)).inserted { continue }
            for t in surfaces where t.id != q.at { for h in links(surf(q.at), t, q.x, goal, face) {
                let D = h.a - q.x, e = last?.fit.map { clamp(last!.a + D, $0[0], $0[1]) - last!.a } ?? 0, way = abs(D - e) > 150 ? sign(D) : q.dir, turns = (way != q.dir ? 1.0 : 0) + (way != h.dir ? 1 : 0)
                var cost = q.cost + abs(D) / how.pace + turns * how.turn, extra = 0.0
                if t.id == id, let goal { extra = abs(h.b - goal) / how.pace + (face != 0 && h.dir != face ? AWAY : 0) }
                cost = cost + extra + 1.6 + h.doubt
                var hops = q.hops; if e != 0 { hops[hops.count - 1].a += e; hops[hops.count - 1].b += e }; hops.append(h)
                open.append(Node(at: t.id, x: h.b, dir: h.dir, cost: cost, hops: hops)) } } }
        return nil }
    /// 一跳一跳走过去。h 犹豫：大了先蹲一次不跳；pace 赶过去的走法。每一跳高一点低一点、蓄得久一点短一点；连着跳时后面的更干脆。急的时候跑过去，边跑边看准，蹲下就蓄；朝着同一头连着跳，落地沉下去那一下直接接着蓄。跑着过去又正好朝着要跳的那边，就不停下来。fail 这回要失手：头一处够高、能挂得住的沿，扒上去又滑下来，后面不跳了，返回 true
    @discardableResult func climb(_ hops: [Hop], h doubt: Double = 0, pace: String? = nil, fail: Bool = false) -> Bool {
        let p = plan, bad = fail ? hops.firstIndex { $0.side != 0 && surf($0.to).y - surf($0.from).y >= HANG } ?? -1 : -1
        for (i, h) in hops.enumerated() {
            if h.from == surfaces[0].id { cross(h.a) }; fence()
            let s = surf(h.from), t = surf(h.to), up = t.y > s.y, hi = up ? t : s, z = !isFloor(s) ? s.z : s.z - t.z > 80 ? 20 : clamp(t.z, -60, 60) // 离开台面以前不往前后挪，那段放进弧线里
            func off() -> Double { abs(p.tr.x.end - h.a) }
            let u = urge(), next = i + 1 < hops.count ? hops[i + 1] : nil
            if i != bad && i + 1 != bad && (p.hot != nil || u != 0 && pace == nil && (h.a - p.tr.x.end) * h.dir > 0 && u * off() > 300) { bound(h, next); continue } // 顺着跑过去的，不停，带着速度起跳
            if u != 0 && hie(h.a, z, h.dir, pace) {} else if off() >= 260 { var o = Ask(); o.events = 0; o.pace = pace ?? "快走"; p.arrive(h.a, z, (h.a - p.tr.x.end) * h.dir < 0 && off() < 1100 ? -h.dir : h.dir, o) } // 顺着来的方向停，再原地转身
            if u != 0 && p.dir != h.dir { p.wheel(0.6, 0.45) }
            if off() > (u != 0 ? 80 : 24) || p.dir != h.dir { var o = Ask(); o.x = h.a; o.face = h.dir; p.stroll(o) }
            p.settle()
            var o = Ask(); o.x = h.b; o.z = t.z; o.deck = t; o.edge = h.side < 0 ? hi.x0 : hi.x1; o.clear = up ? lerp(46, 104, p.rnd()) : lerp(22, 58, p.rnd()) + (h.side != 0 ? 0 : 40)
            let w = lerp(lerp(0.68, 1.25, p.rnd()), 0.68, u) * (i > 0 ? 0.85 : 1); o.wait = w; o.look = w * (1 - u)
            if i == 0 && doubt > 0.35 || h.doubt > 3 && p.rnd() < min(0.5, h.doubt / 18) { p.balk(t) } // 心里没底：蹲一次又没跳
            if i == bad { p.slip(o); return true }
            if h.hard { p.hoist(o) } else { p.leap(o) }
            if u != 0, let next, next.dir == p.dir, abs(next.a - p.tr.x.end) < 80 { p.t -= 0.45 } }
        return false }
    /// 疯跑的路上挡着钻得进去的东西：跑到跟前，从上面一跃而过，速度带着走。对面没有落脚的地方就不过去
    func hurdle(_ X: Double) {
        let p = plan
        while let b = between(p.tr.x.end, X, LEAPT) {
            let s = sign(b.x - p.tr.x.end), R = b.half + LEAPT, to = b.x + s * R; if to < space[0] || to > space[1] { return }
            fence(); if s != p.dir { p.whip(1e3) }; p.room[s > 0 ? 1 : 0] = b.x - s * R
            if !p.sprint(b.x - s * (R + 170), 0) { p.gather(); if p.hot == nil { p.runTo("jog", b.x - s * (R + 60)); p.coil(-10, 0.5) } } // 蹬出去那一下还要往前 170
            let hot = p.hot; p.hot = nil; var o = Ask(); o.x = to; o.deck = p.deck; o.clear = b.H + 285; o.hot = hot; o.carry = true; p.fly(o) } }
    /// 疯跑：一条路线从头跑到尾，中间不回到站姿。on 跳上（跳下）那个面，x 跑到那里，wall 冲到那面墙蹬一脚弹回来
    func romp(_ list: [Intent.Leg]) {
        let p = plan, v = p.navAt(p.t).v
        func whip(_ room: Double) { fence(); p.whip(room) }
        func sprint(_ X: Double, _ cut: Double? = nil) -> Bool { fence(); return p.sprint(X, cut) }
        func down() { fence(); p.windDown() }
        func room() -> Double { let x = p.tr.x.end, r = range(x); return p.dir > 0 ? r[1] - x : x - r[0] }
        ends = true; if p.nook != nil { cross(list[0].spot ?? way(list[0].on)?.first?.a ?? p.tr.x.end) }; p.hot = v > 200 ? Hot(V: v) : nil
        for (i, q) in list.enumerated() {
            let next = i + 1 < list.count ? list[i + 1] : nil, S = p.deck, x = p.tr.x.end; var id = q.on, goal = next?.spot
            if id == nil, let to = q.spot, !(max(to, S.x0) <= S.x1 && to >= S.x0) { id = surfaces[0].id; goal = to }
            if id != nil && id != p.deck.id {
                let hops = way(id, x, goal), then = q.on != nil ? next : q, n = q.on != nil ? i + 2 : i + 1, after = n < list.count ? list[n] : nil
                if let hops { for (j, h) in hops.enumerated() { bound(h, j + 1 < hops.count ? hops[j + 1] : nil, then, after) } }
                if q.on != nil || hops == nil { continue } }
            if q.on != nil { continue }
            hurdle(q.wall ?? q.x!); let r = range(p.tr.x.end), X = q.wall ?? clamp(q.x!, r[0], r[1]), to = sign(X - p.tr.x.end); if to != 0 && to != p.dir { whip(room()) }
            if q.wall != nil {
                let back = WALL.reach + ZIP * (0.17 + WALL.touch)
                if !sprint(X - p.dir * back, 0) { p.gather(); if p.hot == nil { p.coil(-6, 0.35); p.hot = Hot(V: 0, lift: [:]) } }
                if p.hot!.lift == nil { p.hot!.lift = [:] }; p.wallKick(X); continue }
            // 接下来还要往同一头去，就从这里穿过去，不停
            var on = next?.spot; if on == nil, let next, next.on != p.deck.id, let h = way(next.on, X)?.first { on = h.side == 0 ? h.b : h.a }
            let s = on.map { sign($0 - X) } ?? 0; if s != 0 && s == p.dir && (next!.on == nil || p.dir * (on! - X) > 0) { continue }
            if s != 0 { _ = sprint(X, 0.5); whip(room()) } else if !sprint(X) { if p.hot != nil { down() } else if abs(X - p.tr.x.end) > 30 { var o = Ask(); o.x = X; p.stroll(o) } } }
        if p.hot != nil { down() }; ends = false; p.settle() }
    /// 一跳：能带着跑就带着跑起跳。next 后面那一跳，then 路线的下一项，after 再下一项
    func bound(_ h: Hop, _ next: Hop?, _ then: Intent.Leg? = nil, _ after: Intent.Leg? = nil) {
        let p = plan, s = surf(h.from), t = surf(h.to), up = t.y > s.y, clear = up ? 60.0 : 34, A = p.arc(t.y, clear), lo = s.x0 + 150, hi = s.x1 - 150, sg = h.dir, end = h.side != 0, E = up ? t : s, e = !end ? 0 : h.side < 0 ? E.x0 : E.x1, fast = ZIP * (0.19 + A.T)
        if h.from == surfaces[0].id { hurdle(h.a) }; fence(); if sg != p.dir { p.whip(abs(p.room[sg > 0 ? 0 : 1] - p.tr.x.end)) }
        let x = p.tr.x.end, D = sg * (h.b - x); var a = h.b - sg * fast
        if end && up { a = e - sg * clamp(sg * (e - a), CAN.out, 660) }
        if end && !up { a = p.hot != nil && sg * (h.a - x) < 300 ? x : h.a } // 刚落台、离沿不远：脚一点就接着跳
        if !end { let go = max(0, sg * (h.a - x)); a = x + sg * min(go, up ? max(D - min(fast, 720), min(go, GAITS["zoom"]!.min + 10)) : 900) } // 往台上斜着跳：跑得起来就早些起跳，让速度带过去
        a = clamp(a, max(lo, space[0]), min(hi, space[1]))
        if p.offBeat() && end && up { a = x + sg * max(sg * (a - x), sg * (e - x) - CAN.out) } // 步子不在点上：尽量多跑两步再跳
        fence(); let ran = p.sprint(a, 0); if !ran { p.gather() }
        if !ran && p.hot == nil {
            let x = p.tr.x.end, tight = end && up ? CAN.out - sg * (e - x) : 0; var o = Ask(); o.face = sg
            if tight > 150 { p.runTo("jog", x - sg * tight, o) } else if tight > 0 { o.x = x - sg * tight; p.stroll(o) } // 离沿太近：退到够得着为止
            p.coil(up ? -10 : 8, 0.32) }
        let X = p.tr.x.end, V = p.hot?.V ?? 0; var b = h.b
        if !up { // 往下跳：速度多快就飞多远，但不飞过要去的地方
            let least = end ? abs(e - X) + CAN.out * 0.8 : CAN.off[0]; b = X + sg * clamp((V == 0 ? 420 : V) * (0.19 + A.T), least, end ? abs(e - X) + 640 : 640)
            if next == nil, let then, then.on == nil, let to = then.x, (to - X) * sg > 0 { b = X + sg * max(min(sg * (b - X), sg * (to - X)), least) }
            b = clamp(b, max(space[0], t.x0 + 190), min(space[1], t.x1 - 190)) }
        var to = 0.0; if let next { to = next.dir } else if let then { to = sign((then.spot ?? surfaces.first { $0.id == then.on }?.x0 ?? b) - b) }
        let near = next == nil && after == nil && then != nil && then!.on == nil && then!.x != nil && abs(then!.x! - b) < 420 // 就到了，落地就收
        let carry = to != 0 && !near && (next != nil ? next!.dir == sg : to == sg || isFloor(t)), hot = p.hot; p.hot = nil
        var o = Ask(); o.x = b; o.z = t.z; o.deck = t; o.clear = clear; o.hot = hot; o.carry = carry; p.fly(o); if !carry && to != 0 { p.t -= 0.4 } } // 落地就要掉头再跳，不等全站直
    /// 路线走不走得通。走不通返回原因
    func astray(_ route: [Intent.Leg]) -> String? {
        if route.isEmpty || route.count > 12 { return "invalid-route" }
        for q in route {
            guard let on = q.on else { guard let x = q.spot, x.isFinite else { return "invalid-route" }; if x < space[0] - 400 || x > space[1] + 400 { return "invalid-x" }; continue }
            if !surfaces.contains(where: { $0.id == on }) { return "unknown-surface" }
            if on != plan.deck.id && way(on) == nil { return "unreachable" } }
        return nil }
    /// 从这里扑到面 id 上 X 处的东西：落在哪、跳多高才不刮到两头的沿；两个面纵深不同，弧线就一路斜过去。扑不到返回 nil。x0、d 是从哪、朝哪边扑，不给就是眼下。近的矮而快，远的高而长
    func vault(_ X: Double, _ id: String? = nil, _ from: Double? = nil, _ facing: Double? = nil) -> Vault? {
        let p = plan, x0 = from ?? p.tr.x.end, d = facing ?? p.dir, s = p.deck, t = surf(id ?? s.id), same = t.id == s.id, dy = t.y - s.y, J = clamp(d * (X - x0) - 148 * cos(0.3) - POUNCE.grab, POUNCE.hop[0], POUNCE.hop[1]), b = p.nook != nil ? den(nil, p.nook!.x) : nil, front = dy < 0 && t.z - s.z > 120
        if dy > POUNCE.up || -dy > POUNCE.down { return nil }; var x = x0 + d * J
        if let b { if d * (x - b.x) < b.half + 365 { return nil } } else {
            let r = same ? range(x0) : P2(max(space[0], t.x0 + 190), min(space[1], t.x1 - 190)); if !same && (x < r[0] - 60 || x > r[1] + 60) { return nil }
            x = clamp(x, r[0], r[1]); if dy < 0 && !same && !front && d * (x - (d > 0 ? s.x1 : s.x0)) < 150 { return nil } } // 往下扑要整个身子都出了台沿；落处在台子前面就不用，从前沿跳出去
        var c = max(POUNCE.clear[0] + (POUNCE.clear[1] - POUNCE.clear[0]) * J / POUNCE.hop[1], b != nil ? 150 : front ? 130 : 0)
        while c < 300 {
            let A = p.arc(t.y, c), v = abs(x - x0) / A.T; func over(_ e: Double, _ y: Double, _ m: Double) -> Bool { let q = d * (e - x0) + m; return q <= 0 || q / v >= A.T || s.y + A.at(q / v) > y }
            if same || front || (dy < 0 ? over(d > 0 ? s.x1 : s.x0, s.y - 46, 150) : over(d > 0 ? t.x0 : t.x1, t.y - 40, -150)) { var o = Ask(); o.x = x; o.deck = t; o.clear = c; o.z = same ? nil : t.z; o.cross = b != nil; return Vault(ask: o, T: A.T) }
            c += 15 }
        return nil }
}
