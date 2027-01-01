import Foundation

public enum Need: String, CaseIterable, Codable { case food, thirst, fun, rest, sleep, clean, curious, love, safe, space }
/// 一步做什么。不带说明的字就是动作名
public indirect enum Step: ExpressibleByStringLiteral, Equatable {
    public enum Deck { case itself, perch, floor } // 它自己、最矮的那块、地上
    case act(String), stay(String), go(Deck), behind, fetch(String), any([Step]) // 按先后，前一个做不到才换
    case to(String) // 只说目的（看、闻、舔……）：身体报出此刻的办法，大脑挑一个
    case pounce // 整个身子扑上去：在地上就扑地上，举着就蹿起来
    case reach(String?) // 够到它，够到了用嘴做什么；nil 是只用爪子
    public init(stringLiteral s: String) { self = .act(s) }
    /// 几个办法，前一个做不到换下一个
    var choices: [Step] { if case .any(let a) = self { return a }; return [self] }
    var stays: Bool { if case .stay = self { return true }; return false }
    // 目的，哪些动作能达到由动作自己写
    static let look = to("look"), smell = to("smell"), lurk = to("lurk"), limber = to("limber"), rub = to("rub"), greet = to("greet"), groom = to("groom"), idle = to("idle"), savor = to("savor")
}
/// 一种做法。最后那段说它对什么样的东西适用；东西此刻的样子变了，就不成立了
/// pull 多想；always 不缺也有这么想要；from 缺到这个程度才会想；cry 边做边叫，隔几秒一声；gain 做完满足多少；tire 做一回腻几分，十几分就是好一阵子没兴趣。name 用来记“腻了、爱做”，定了别改
public final class Way {
    public let name: String, need: Need, pull, always, from, cry, gain, tire: Double, steps: [Step], plan: ((Scene) -> Step?)?, fits: (Thing) -> Bool
    init(_ name: String, _ need: Need, _ pull: Double, always: Double = 0, from: Double = 0, cry: Double = 0, gain: Double = 0, tire: Double = 1, _ steps: [Step] = [], plan: ((Scene) -> Step?)? = nil, fits: @escaping (Thing) -> Bool = { _ in true }) { self.name = name; self.need = need; self.pull = pull; self.always = always; self.from = from; self.cry = cry; self.gain = gain; self.tire = tire; self.steps = steps; self.plan = plan; self.fits = fits }

    /// 会去够高处的：举在半空的东西，只有这样的做法用得上
    var reaches: Bool { plan != nil || steps.contains { $0.choices.contains { if case .reach = $0 { return true }; return $0 == .pounce } } }

    /// 走到哪一步了：做过几步、失手几回、上一步是什么；它离得远不远、够不够得着、是不是举着飞着
    public struct Scene { let o: Thing, n, miss: Int, last: Step?, far, can, below, aloft, up, yours: Bool, need: Double, rnd: () -> Double }
    /// 捕猎：远的先埋伏再扑，到了爪边就摆弄，滚远了又埋伏；够不着就干看着；失手几回、玩够了就算了
    static let hunt: (Scene) -> Step? = { q in
        if q.up && q.aloft && (q.below || q.n > 1 && q.rnd() < 0.4) { return .go(.floor) } // 在台上，它在下头，或者总逗不着：下地来
        if q.last == .lurk { return q.up ? .reach(nil) : .pounce } // 埋伏了就一定扑
        if q.miss > 2 || q.n > 9 || q.n > 2 && q.need < 0.1 { return nil }
        if q.up && !q.can { return q.n < 2 ? .any([q.yours ? "stare" : .to("follow"), "stare"]) : q.n == 2 ? (q.yours ? "lookYou" : "chatter") : nil }
        if q.last == .pounce { return .to("toy") } // 扑着了先摆弄
        if q.up { return q.rnd() < 0.3 ? .lurk : .any([.reach(nil), q.yours ? "stare" : "chatter"]) }
        if q.n == 0 && q.rnd() < 0.2 { return .go(.perch) } // 先占个高处
        return q.far && q.rnd() < 0.6 ? .lurk : q.rnd() < 0.9 ? .to("toy") : .smell }
    /// 探索：先留意一下，再挑一种凑近的法子（它长什么样决定能怎么凑近），到了就查看，看明白了就走
    static let explore: (Scene) -> Step? = { q in
        let o = q.o, near = (o.nook ? ["jump", "propped"] : []) + (o.flat != nil ? [.go(.itself), .go(.itself), .go(.itself), o.top < 500 ? "propped" : .to("dare")] : []) + (o.gap ? [.behind] : []) + (o.view ? ["windowWatch"] : []) + (o.loose || o.fresh || o.keeps != nil ? [.smell] : []) as [Step]
        func one(_ a: [Step]) -> Step { a[Int(q.rnd() * Double(a.count))] }
        if q.miss > 1 || q.n > 5 { return nil }
        guard let last = q.last else { return q.rnd() < 0.25 ? .look : one(near) }
        switch last {
        case .look where q.n == 1: return one(near)
        case "jump", "duck": return "peek"
        case "peek": return q.rnd() < 0.6 ? "duck" : nil
        case .to("dare"): return .go(.itself)
        case .go: return "lookDown"
        case "propped", "lookDown", .behind: return q.rnd() < 0.6 ? .look : nil
        case .smell: return q.rnd() < 0.6 ? one([.savor, .smell, "lookYou"] + (o.stuff == "cloth" ? ["flehmen"] : [])) : nil
        default: return nil } }
    /// 亲近：先看看你，再打招呼、顶你、蹭过来、翻肚皮，来一两样
    static let bond: (Scene) -> Step? = { q in
        if q.miss > 1 || q.n > 3 { return nil }
        if q.last == "lie" { return "belly" }
        if q.n == 0 && q.rnd() < 0.7 { return "lookYou" }
        return q.n > 1 && q.rnd() < 0.5 ? nil : [.greet, .greet, "headButt", "warm", "lie"][Int(q.rnd() * 5)] }
    /// 收拾自己：舔几处，挠一挠，抻一抻，次序不定
    static let tidy: (Scene) -> Step? = { q in
        if q.miss > 1 || q.n > 3 || q.n > 1 && q.rnd() < 0.4 { return nil }
        return q.n == 0 && q.rnd() < 0.5 ? "sit" : [.groom, .groom, .groom, "lickPaw", "scratch", .limber][Int(q.rnd() * 6)] }
    /// 没什么可弄的时候：看看、听听、发会儿呆
    static let gaze: (Scene) -> Step? = { q in q.n > 1 || q.miss > 1 ? nil : [.look, .look, "listen", "daze"][Int(q.rnd() * 4)] }

    /// 他会做的事，全在这一张表里。不许写某样东西的名字
    public static let all: [Way] = [
        // 小的、会滚的：玩
        Way("捕猎", .fun, 2, tire: 0.4, plan: hunt) { $0.toy || $0.flies },
        Way("探索", .curious, 0.9, gain: 0.3, tire: 0.8, plan: explore) { $0.nook || $0.flat != nil || $0.gap || $0.view || $0.fresh || $0.keeps == "food" || $0.loose && $0.size == 0 },
        Way("张望", .curious, 0.45, gain: 0.12, plan: gaze) { $0.itself },
        Way("亲近", .love, 1, gain: 0.3, plan: bond) { $0.person },
        Way("收拾自己", .clean, 1, gain: 0.4, plan: tidy) { $0.itself },
        Way("叼去送你", .love, 1, gain: 0.3, [.fetch("spot"), "lookYou", .greet]) { $0.toy && $0.stuff == "cloth" && !$0.yours },
        Way("闻醉了", .fun, 8, always: 0.7, gain: 0.3, tire: 12, ["sniff", .savor, "lie", "roll", .any(["kickBall", "roll"]), "belly", "roll", "playful", "dash"]) { $0.scent && !$0.held },
        // 会飞的：够不着，馋得牙齿打颤
        // 能上去的平面
        Way("探头看你", .love, 1.2, gain: 0.2, [.go(.itself), "peekOut", "lookYou"]) { $0.flat != nil },
        Way("上面歇着", .rest, 0.8, [.go(.itself), .stay("rest")]) { $0.flat != nil },
        Way("上面睡", .sleep, 0.4, from: 0.6, [.go(.itself), .stay("sleep"), .limber]) { $0.flat != nil && $0.stuff == "carpet" },
        // 软的窝
        Way("就地睡", .sleep, 0.25, from: 0.75, ["yawn", "lie", .stay("sleep"), .limber]) { $0.itself },
        Way("踩一踩睡", .sleep, 1.6, from: 0.6, ["walk", "yawn", "knead", .stay("sleep"), .limber]) { $0.walls > 0 && $0.stuff == "cloth" },
        Way("转一圈睡", .sleep, 1.6, from: 0.6, ["walk", "lie", "resettle", .stay("sleep"), .limber, "shake"]) { $0.walls > 0 && $0.stuff == "cloth" },
        // 钻得进去的
        Way("里面歇着", .rest, 0.8, ["jump", .stay("rest")]) { $0.nook },
        Way("躲进去", .safe, 9, ["jump", "duck", "peek", .stay("rest")]) { $0.nook },
        Way("掏", .fun, 0.6, gain: 0.15, ["dig"]) { $0.nook },
        Way("掏出灰", .fun, 0.3, gain: 0.15, ["dig", "sneeze"]) { $0.nook && $0.stuff == "card" },
        // 粗糙的
        Way("磨爪", .clean, 1.3, gain: 0.25, ["claw"]) { $0.stuff == "rope" && !$0.touch.isEmpty },
        Way("蹭脸", .love, 0.6, gain: 0.2, [.rub, .rub]) { $0.stuff == "rope" && !$0.touch.isEmpty },
        // 吃的、喝的。自己拿不到就求人：先下地叫你，边走边回头带过去，站定了再往那边甩头
        Way("扒着抢", .food, 18, always: 0.5, cry: 1.6, [.any([.reach("crunch"), "fidget"]), .any([.reach("crunch"), "pawGlass"]), .any([.reach("crunch"), "fidget"])]) { $0.size > 0 && !$0.hand },
        Way("从台上拨下来", .food, 18, always: 0.5, ["edgePaw", .any(["crunch", "beg"])]) { $0.size > 0 && !$0.hand && $0.on != nil },
        Way("舔", .food, 18, always: 0.5, [.any(["lickTreat", .reach(nil), "fidget"]), .any(["lickTreat", .reach(nil), "pawGlass"])]) { $0.size > 0 && $0.hand },
        Way("喝", .thirst, 2, from: 0.4, gain: 0.8, ["drink"]) { $0.drink },
        Way("领你去拿", .food, 0.9, gain: 0.25, [.go(.floor), "meow", "leadOn", "askLook", "meow"]) { $0.keeps == "food" && $0.open == false },
        Way("扒门给你看", .food, 0.78, gain: 0.25, [.go(.floor), "pawDoor", "askLook", "pawDoor"]) { $0.keeps == "food" && $0.open == false },
        Way("门开了快给", .food, 6, always: 0.5, ["walk", "askLook", "meow", "pawGlass"]) { $0.keeps == "food" && $0.open == true },
        // 看得到外面的、刚响过的
        // 你
        // 不用东西
        Way("就地歇", .rest, 0.7, always: 0.3, [.stay("rest")]) { $0.itself },
        Way("打滚", .fun, 0.4, gain: 0.1, ["lie", .to("romp")]) { $0.itself },
        Way("疯跑", .fun, 0.8, gain: 0.25, ["dash"]) { $0.itself },
        Way("逗自己", .fun, 0.35, gain: 0.1, ["tailWatch", .to("romp")]) { $0.itself },
        Way("追尾巴", .fun, 0.3, gain: 0.15, ["tailWatch", "chaseTail"]) { $0.itself },
        Way("缩着看", .safe, 6, gain: 0.3, ["observe", "huddle", "observe"]) { $0.itself },
        Way("炸毛", .safe, 6, gain: 0.3, ["archBack", "observe"]) { $0.itself },
    ]
}
