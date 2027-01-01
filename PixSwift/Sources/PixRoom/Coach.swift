// 一起练：猫带，人跟。他做到哪一步，人跟到哪一步，不用碰屏幕。
// 长的一下分四步：收紧（很快）、保持、松开（很快）、休息。短的一下没有保持。先做十下长的，再做十下短的，照英国盆底物理治疗师协会（POGP）的手册。
// 休息和保持一样长或更长（从头读完的论文里写了秒数的多半这么做，没有一篇比较过哪种好）。休息时他一直看着你，不干别的，不然像是练完了。随机的只有怎么分组、多歇零点几秒，总量不变。手机不知道你真收了没有，所以不打分
import Foundation
import PixBody
import SwiftUI

public final class Coach {
    public enum Step: String { case tighten = "收紧", hold = "保持", release = "松开", rest = "休息", ready = "准备", quick = "收", off = "松", over = "练完了" }
    /// 时间表的一行：哪一步、几秒、他开始做什么（空着就接着上一行的）、手机在第几秒震多重。一回练习就是一列这样的行，别处不许指挥他
    public struct Row { public let step: Step; public var sec: Double; public var act: String? = nil, hold: Double? = nil, pace = 1.0, slow = true; public var taps: [(at: Double, hard: Double)] = [] }
    public static let count = 10, top = 10.0
    private static let snap = 0.8, lead = 1.2, least = 3.6, early = 0.15 // 收紧、松开各显示多久；提前多久站起来；动作比字早一点点动，正好对上

    // 不看字也要看得懂，所以一个意思只有一种样子，换样子只改下面这几行：
    // 收紧要一下子绷起来、往上提，还得绷得住。往下压的（埋伏）不能用，会让人跟着往下使劲
    /// 长的一下。手机一下一下地震，越来越重
    private static func long(_ h: Double) -> [Row] { let all: [(at: Double, hard: Double)] = stride(from: 0, to: h, by: 0.25).map { a in (at: a, hard: 0.3 + 0.6 * a / h) }
        return [Row(step: .tighten, sec: snap, act: "clench", hold: min(10, h + 0.1), taps: all.filter { $0.at < snap }), Row(step: .hold, sec: h - snap, taps: all.filter { $0.at >= snap }.map { p in (at: p.at - snap, hard: p.hard) })] }
    /// 松开（绷紧自己会一下塌下来，等它塌完再趴）、趴着半眯眼陪你、站起来叫你准备。不短于保持，多歇零到零点六秒；最少三秒六（least），短了他来不及趴下再站起来，休息和准备就分不清
    private static func pause(_ h: Double, _ more: Double) -> [Row] { let r = max(least, h) + 0.6 * more - snap - lead
        return [Row(step: .release, sec: snap), Row(step: .rest, sec: 1, act: "loaf"), Row(step: .rest, sec: r - 1, act: "restWith", hold: max(0.6, r - 1)), Row(step: .ready, sec: lead, act: "stand", taps: [(0, 0.4), (0.18, 0.4)])] }
    /// 短的：收一秒松一秒
    private static func shorts(_ n: Int) -> [Row] { (0..<n).flatMap { _ in [Row(step: .quick, sec: 1, act: "clench", hold: 1, slow: false, taps: [(0, 1)]), Row(step: .off, sec: 1, slow: false)] } }
    private static let last = Row(step: .over, sec: 7, act: "wellDone", slow: false)

    /// 一回总是长的十下、短的十下，怎么分组每回换：没有研究说一定要先长后短，读过的论文里有整段先长后短的，也有几下长的接几下短的
    private static let groups: [[(long: Int, short: Int)]] = [[(10, 10)], [(5, 5), (5, 5)], [(4, 3), (3, 3), (3, 4)]]
    public static func plan(_ h: Double, _ rnd: () -> Double) -> [Row] { let g = groups[min(groups.count - 1, Int(rnd() * Double(groups.count)))]
        var out = [Row(step: .ready, sec: 2, act: "stand")]
        for (k, q) in g.enumerated() {
            for _ in 0..<q.long { out += long(h) + pause(h, rnd()) }
            out += shorts(q.short); if k + 1 < g.count { out.removeLast(); out += pause(h, rnd()) } }
        return out + [last] }

    unowned let room: Room; public private(set) var on = false, rows: [Row] = []
    private var i = 0, t = 0.0, told = -1, n = 0, gave: [Double] = [] // 走到哪一行、这一行几秒了、指挥到哪一行；撑到几秒就提前松的
    /// 你现在一下撑几秒，从三秒起。提前松了就按你撑到的来；顺顺当当练满十四天，加一秒（论文里多是四周加两秒），同一天练几回只算一天
    public private(set) var hold: Double { get { let h = UserDefaults.standard.double(forKey: "pix.coach.hold"); return h == 0 ? 3 : h } set { UserDefaults.standard.set(min(Self.top, max(2, newValue)), forKey: "pix.coach.hold") } }
    private var clean: Int { get { UserDefaults.standard.integer(forKey: "pix.coach.clean") } set { UserDefaults.standard.set(newValue, forKey: "pix.coach.clean") } }
    public var tick: (Double) -> Void = { _ in }, finished: () -> Void = {}
    /// 今天是哪一天，检查时可以拨
    public var today: () -> Int = { Int((Date.now.timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT())) / 86400) }
    public init(_ r: Room) { room = r }
    public func start() { on = true; room.cat.hold(true); rows = Self.plan(hold) { Double.random(in: 0..<1) }; i = 0; t = 0; told = -1; gave = [] }
    public func stop() { on = false }

    public func step(_ dt: Double) { guard on else { return }
        for p in rows[i].taps where p.at >= t && p.at < t + dt { tick(p.hard) }; t += dt
        if t >= rows[i].sec { t -= rows[i].sec; i += 1; if i == rows.count { return stop() }; if i + 1 == rows.count { done() } }
        while told < i || (told == i && i + 1 < rows.count && t > rows[i].sec - Self.early) { told += 1; lead(rows[told]) } }
    /// 唯一指挥他的地方：表走到哪一行，就叫他做哪一行的
    private func lead(_ r: Row) { guard let k = r.act else { return }; n += 1; let q = Intent("coach\(n)", k); q.hold = r.hold; q.manner = .init(v: r.pace, fail: false); _ = room.body.life.submit(q) }
    /// 撑不住了，点一下：他马上松开。刚开始那一秒多半是碰错，不算。长的提前松了两回，说明肌肉累了，只做剩下的短的
    public func ease() { guard on, rows[i].step == .hold, t + Self.snap > 1, t < rows[i].sec - 0.3 else { return }
        gave.append(t + Self.snap); rows[i].sec = t; rows[i + 1].act = "loaf" // 他还绷着，得叫他松
        if gave.count == 2 { rows = rows[...i] + Self.pause(hold, 0) + Self.shorts(Self.count - rows[...i].filter { $0.step == .quick }.count) + [Self.last] } }
    /// 进到最后一行就算练完，这时走开也算数。撑不住一回最多减两秒
    private func done() { finished(); guard gave.isEmpty else { clean = 0; hold = max(hold - 2, gave.min()!.rounded(.down)); return }
        let k = "pix.coach.day", d = today(); if UserDefaults.standard.integer(forKey: k) != d { UserDefaults.standard.set(d, forKey: k); clean += 1 }; if clean >= 14 { clean = 0; hold += 1 } }
    /// 此刻是哪一步、保持过了几成、是长的还是短的、这一段做到第几下
    public var now: (step: Step, part: Double, slow: Bool, nth: Int)? { guard on else { return nil }; let r = rows[i], s = r.step
        let part = s == .tighten ? t / (r.sec + rows[i + 1].sec) : s == .hold ? (t + Self.snap) / (r.sec + Self.snap) : t / r.sec
        return (s, min(1, part), r.slow, rows[...i].filter { $0.step == (r.slow ? .tighten : .quick) }.count) }
}

/// 练习室的界面。没开始时底下一个大按钮；练的时候上面一个字、一条线。不练时这里什么都不刷新
public struct CoachView: View {
    let player: Player; @Binding private var running: Bool; @Binding private var go: Bool; @AppStorage("pix.coach.told.lead") private var told = false; @State private var tell = false
    /// running 正在练；go 从提醒点进来的，直接开始
    public init(_ p: Player, _ running: Binding<Bool>, go: Binding<Bool> = .constant(false)) { player = p; _running = running; _go = go }
    private func set(_ on: Bool) { player.practice(on); running = on }
    /// 第一次先讲怎么做
    private func begin() { if told { set(true) } else { tell = true } }
    private let green = Color(red: 0.18, green: 0.43, blue: 0.37)
    public var body: some View {
        VStack(spacing: 10) {
            if running { TimelineView(.periodic(from: .now, by: 1.0 / 20)) { _ in let c = player.sync { player.coach?.now }
                let up = [.tighten, .hold, .quick].contains(c?.step), slow = c?.slow != false
                VStack(spacing: 10) { Text(c?.step == .over ? "可以动了" : "跟着他，\(slow ? "长的" : "短的")第 \(max(1, c?.nth ?? 1)) 下，共 \(Coach.count) 下").font(.headline)
                    Text(c?.step.rawValue ?? "准备").font(.system(size: 60, weight: .bold, design: .rounded)).opacity(up ? 1 : 0.5)
                    Capsule().fill(.black.opacity(0.12)).frame(width: 220, height: 10).overlay(alignment: .leading) { Capsule().fill(Color(red: 0.18, green: 0.43, blue: 0.37)).frame(width: 220 * (c?.part ?? 0)) }.opacity(slow && up ? 1 : 0) // 只有保持时有条：休息时条慢慢退，会像是要慢慢松
                    HStack(spacing: 7) { ForEach(0..<Coach.count, id: \.self) { k in Circle().fill(k < (c?.nth ?? 0) ? Color(red: 0.18, green: 0.43, blue: 0.37) : .black.opacity(0.15)).frame(width: 8, height: 8) } }
                }.padding(.horizontal, 28).padding(.vertical, 12).background(.white.opacity(0.72), in: .rect(cornerRadius: 24)).onChange(of: c == nil) { _, over in if over { set(false) } } }.allowsHitTesting(false).padding(.top, 40) }
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                if running { Button { set(false) } label: { Text("不练了").padding(.horizontal, 22).frame(height: 48).background(.white.opacity(0.85), in: .capsule) } }
                else { Button { tell = true } label: { Text("怎么做").padding(.horizontal, 20).frame(height: 54).background(.white.opacity(0.85), in: .capsule) }
                    Button(action: begin) { Text("开始练").font(.headline).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 54).background(green, in: .capsule) } } }.buttonStyle(.plain).padding(.horizontal, 14) }
        .onDisappear { running = false }
        .onChange(of: go, initial: true) { _, on in if on { go = false; if !running { begin() } } }
        .padding([.top, .horizontal], 10).foregroundStyle(Color(red: 0.2, green: 0.16, blue: 0.12)).environment(\.colorScheme, .light)
        .alert("跟着他收和放", isPresented: $tell) { Button("开始") { told = true; set(true) }; Button("先不练", role: .cancel) {} } message: { Text("""
坐着或躺着。想象同时憋住屁和尿，往里往上提；肚子、屁股和腿不使劲，照常呼吸。

第一次先拿镜子看一眼：会阴往里往上走，就对了；往外鼓就别练，去找盆底物理治疗师。

看他就行，不用碰屏幕。他踮起脚、背拱高，你就一下收紧，他绷多久你保持多久；他闭眼一塌，你就松开，松到底；他趴着，你就休息。他站起来，就是下一下要来了。他侧躺下，就是练完了。撑不住就先松，点一下屏幕，他会跟着你改短。

一共十下长的、十下短的，怎么排每回不一样，跟着他就行。会疼、松不开，就停下去问物理治疗师。怀孕或漏尿，先问医生。别在小便时练。
""") } }
}
