// 一帧怎么来的：
//   一条专用线程跟着屏幕的节拍走。每一拍：① 把世界算到「这一帧亮起来的那一刻」② 求他的姿势 ③ 屋子和猫同一遍画完，一起上屏。
//   主线程（手指、面板、标题栏）不画东西；要看或要改屋子，走 player.sync，等手上这一拍算完再进去。
//   主线程再忙，画面也不等它。
import Metal
import PixArt
import PixBody
import PixCore
import QuartzCore
import SwiftUI

public final class Player: NSObject, CAMetalDisplayLinkDelegate, @unchecked Sendable {
    public let room: Room, drill: Drill, root = CALayer(); private let canvas: Canvas, layer = CAMetalLayer(), gate = NSRecursiveLock()
    private var size = CGSize.zero, scale = 2.0, last: Double?, steps = 0, loop: CFRunLoop?, link: CAMetalDisplayLink?, ask: Float = 60, asleep = true
    /// 面板用：停住、快慢。都在 sync 里改
    public var held = false, pace = 1.0
    /// 每拍各花多少毫秒：想和动、求姿势、备画、交给显卡。最近的平均
    public private(set) var cost = (think: 0.0, pose: 0.0, stage: 0.0, cat: 0.0)
    public init(_ room: Room) { self.room = room; drill = Drill(room); canvas = Canvas(face: room.open ? 512 : 1024) /* 桌面上他只有手机上的几分之一大 */; super.init()
        layer.device = canvas.device; layer.pixelFormat = .bgra8Unorm; layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB); layer.isOpaque = !room.open; canvas.clear = room.open; layer.anchorPoint = .zero; layer.maximumDrawableCount = 3; root.masksToBounds = true; root.addSublayer(layer); still.isHidden = true; still.contentsGravity = .resize; root.addSublayer(still); jamb.zPosition = 10; root.addSublayer(jamb); if !room.open { root.backgroundColor = CGColor(red: 0.72, green: 0.6, blue: 0.49, alpha: 1) }
        slide.open = { [unowned self] in open($0) }; slide.arrive = { [unowned self] in arrive($0, $1) }; slide.moved = { [unowned self] in lay(); if slide.to == nil, sync({ !swapped }) { lift() } }
        room.hitsCat = { room.body.pose.hit($0, $1) != nil } }

    // ---------- 别的屋子：练习室、厨房。去那边的时候家里原样停着，他的大脑也停着，由那间的程序叫他做什么 ----------
    private var side: Room?, wish = false; public private(set) var coach: Coach?
    /// 练习时手机一下一下地震；练完了一回
    public var tick: (Double) -> Void = { _ in }, finished: () -> Void = {}
    /// 此刻在画的那间
    private var here: Room { side ?? room }
    /// 在哪间、滑到哪了，界面也看它
    public let slide = Slide()
    private func make(_ p: Place) -> Room { let g = Room(nil, place: p); g.ear.mute = true; g.cat.hold(true); g.hitsCat = { [unowned g] in g.body.pose.hit($0, $1) != nil }; g.step(0, size: size); return g }
    /// 门推开了：隔壁先放一张没有猫的图
    private func open(_ p: Place) { let r = p == .home ? room : make(p), q = sync { if p == .home { drill.free() }; return (Stage.pieces(r.world, hour: r.hour, cat: r.body.x, dent: 0, place: p), r.camera) }
        next = p == .home ? nil : r; still.contents = Canvas.still(q.0, q.1, size, scale); still.opacity = 1; still.isHidden = false }
    private var next: Room?; private let still = CALayer(), jamb = Jamb()
    /// 停稳了：换成真的那间。side 是往哪边走的，0 是直接到，他已经在屋里
    private func arrive(_ p: Place, _ d: Double) { let r = p == .home ? nil : next ?? make(p); next = nil
        sync { coach = nil; wish = false; if side == nil { held = false; pace = 1; drill.free(); room.sway(false); room.up(0, lost: true) }; side = r; swapped = true; if d != 0 { here.enter(-d) }; last = nil; fresh = true }
wake() }
    /// 真的那间画出第一帧了，把图揭掉。之前一直盖着，不会闪一下旧的
    private func lift() { guard slide.to == nil, !still.isHidden else { return }; CATransaction.begin(); CATransaction.setAnimationDuration(0.12); CATransaction.setCompletionBlock { [self] in if slide.to == nil { still.isHidden = true; still.contents = nil } }; still.opacity = 0; CATransaction.commit() }
    private var swapped = false
    /// 各样东西此刻该在哪：画面、隔壁的图、门框、玩具架
    private func lay() { let w = size.width, x = (slide.offset(slide.at) ?? 0) * w; CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        layer.setAffineTransform(CGAffineTransform(translationX: x, y: 0)); let q = slide.to.flatMap { slide.offset($0) }.map { $0 * w } ?? 0; still.frame = CGRect(x: q, y: 0, width: w, height: size.height); jamb.isHidden = !slide.moving
        let edge = slide.to != nil ? max(x, q) : x > 0 ? x : w + x; jamb.frame = CGRect(x: edge - Jamb.wide / 2, y: -20, width: Jamb.wide, height: size.height + 40)
        for l in shelf { l.layer.isHidden = slide.offset(.home) == nil; l.layer.setAffineTransform(CGAffineTransform(translationX: (slide.offset(.home) ?? 0) * w, y: 0)) } }
    /// 在练习室里开始、停下。他还没跑到就等他到了再开始；停下就趴着歇
    public func practice(_ on: Bool) { sync { wish = on; if !on { coach = nil } }; if !on { ask("loaf") } }
    private func begin() { guard wish, let g = side, g.place == .gym, g.coming == nil else { return }; wish = false; let c = Coach(g); c.tick = { [unowned self] in tick($0) }; c.finished = { [unowned self] in finished() }; c.start(); coach = c }
    /// 在别的屋子里叫他做个动作。练着的时候只听教练的
    public func ask(_ k: String) { sync { guard let side, coach == nil, side.coming == nil else { return }; asked += 1; _ = side.body.life.submit(Intent("ask\(asked)", k)) } }; private var asked = 0
    /// 你整个人来逗他：羽毛跟着手机走
    public func sway(_ on: Bool) { sync { room.sway(on) }; wake() }
    /// 练着、逗着的时候手指不碰屏幕，别自己熄了。只在这一处管
    private func wake() {
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = side != nil || sync { room.swaying }
        #endif
    }

    /// 从别的线程看或改屋子，只有这一个门
    public func sync<T>(_ f: () -> T) -> T { gate.lock(); defer { gate.unlock() }; return f() }

    // ---------- 主线程这边：大小、架子、手指 ----------
    private var shelf: [(id: String, layer: CALayer)] = []
    public func layout(_ b: CGRect, _ k: Double) { CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        root.frame = b; layer.setAffineTransform(.identity); layer.frame = CGRect(origin: .zero, size: b.size); slide.wide = b.width; defer { lay() }; layer.contentsScale = k; let px = CGSize(width: (b.width * k).rounded(), height: (b.height * k).rounded()); if px.width > 0, px.height > 0, layer.drawableSize != px { layer.drawableSize = px }; sync { size = b.size; scale = k; fresh = true }
        if shelf.isEmpty, !room.open { shelf = PixCore.Room.shelf.compactMap { q in Stage.icon(q.kind).map { a in let l = CALayer(), b = Stage.crop(a), s = max(b.width, b.height), f = b.insetBy(dx: (b.width - s) / 2 - s * 0.14, dy: (b.height - s) / 2 - s * 0.14)
            l.contents = Canvas.image(a, f, 48 * k / f.width); l.contentsGravity = .resizeAspect; l.backgroundColor = CGColor(red: 1, green: 0.98, blue: 0.94, alpha: 0.88); l.cornerRadius = 14; l.zPosition = 9; root.addSublayer(l); return (q.kind, l) } } }
        for (i, q) in shelf.enumerated() { q.layer.setAffineTransform(.identity); q.layer.contentsScale = k; q.layer.frame = CGRect(x: b.width - 64 - Double(i) * 56, y: b.height - 88, width: 48, height: 48) }; if px.width > 0 { start() } }
    /// 点在架上哪一样：按住就拿出来，拖回来松手就收走
    private func onShelf(_ p: CGPoint) -> String? { shelf.first { $0.layer.frame.insetBy(dx: -3, dy: -8).contains(p) }?.id }
    /// 在架上点一下（没拖出来）是哪一样
    public var tapped: (String) -> Void = { _ in }
    /// 手指（鼠标）底下是什么。架子在屏幕上，别的都问那间屋子
    public func pick(_ p: CGPoint) -> Room.Hit { sync { side == nil ? onShelf(p).map { .shelf($0) } : nil } ?? sync { here.pick(p) } }
    public var full: Bool { sync { room.hand != nil } }
    /// 从菜单里拿一样到手上
    public func give(_ id: String, _ p: CGPoint, _ t: Double) { at = p; sync { room.down(p, t, .shelf(id)) } }

    /// 一根手指从按下到抬起，只会是这几样之一：碰着什么了（on）；还看不出是点还是滑（wait）；在滑着换房间（turn）；不算数（none）
    private enum Finger { case none, on(Room.Hit), wait(Room.Hit), turn }
    private var finger = Finger.none, from = CGPoint.zero, at = CGPoint.zero, since = 0.0, trail: [(x: Double, t: Double)] = []
    public func down(_ p: CGPoint, _ t: Double) { from = p; at = p; since = t; trail = [(p.x, t)]; finger = .none
        if sync({ guard let coach else { return wish }; coach.ease(); return true }) { return } // 练着的时候，点哪都是“撑不住了”
        slide.settle(); let h = pick(p); if h.live || full || room.open { finger = .on(h); sync { here.down(p, t, h) } } else { finger = .wait(h) } }
    public func move(_ p: CGPoint, _ t: Double) { at = p; trail.append((p.x, t)); if trail.count > 12 { trail.removeFirst() }; let dx = p.x - from.x, dy = p.y - from.y
        switch finger {
        case .wait: if hypot(dx, dy) < 12 { return }; if abs(dx) > 1.3 * abs(dy) { from.x += dx > 0 ? 12 : -12; finger = .turn; slide.follow(p.x - from.x) } else { finger = .none }
        case .turn: slide.follow(dx)
        case .on: sync { here.move(p, t) }
        case .none: if full { sync { room.move(p, t) } } } } // 桌面上从菜单拿的，没按着也跟着鼠标
    public func up(_ t: Double, lost: Bool = false) { defer { finger = .none }
        switch finger {
        case .wait(let h): if !lost { sync { here.down(from, t, h); here.up(t) } }
        case .turn: let a = trail.first { t - $0.t < 0.1 } ?? trail.last!, b = trail.last!; slide.release(lost || b.t - a.t < 0.005 ? 0 : (b.x - a.x) / (b.t - a.t))
        case .on(let h): let back = side == nil ? onShelf(at) : nil; sync { here.up(t, lost: lost, away: back != nil) }; if let back, h == .shelf(back), t - since < 0.35 { tapped(back) }
        case .none: if full { sync { room.up(t, lost: lost) } } } }
    /// 停着的时候往前走一帧
    public func nudge() { sync { steps += 1 } }
    /// 看不见的时候整条线程歇着
    public func rest(_ on: Bool) { sync { asleep = on; last = nil; beat = 0; shown = 0 }; tell { [self] in link?.isPaused = on } }

    // ---------- 画面线程 ----------
    private struct Do: @unchecked Sendable { let f: () -> Void }
    private func tell(_ f: @escaping () -> Void) { guard let loop else { return }; CFRunLoopPerformBlock(loop, CFRunLoopMode.commonModes.rawValue, f); CFRunLoopWakeUp(loop) }
    private func start() { guard loop == nil else { return }; let up = DispatchSemaphore(value: 0)
        let t = Thread { [self] in let l = CAMetalDisplayLink(metalLayer: layer); l.delegate = self; l.preferredFrameLatency = 1; l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60); l.add(to: .current, forMode: .common); link = l; l.isPaused = sync { asleep }; loop = CFRunLoopGetCurrent(); up.signal(); while true { autoreleasepool { _ = RunLoop.current.run(mode: .default, before: .distantFuture) } } }
        t.name = "pix.frame"; t.qualityOfService = .userInteractive; t.start(); up.wait() }
    private var fresh = true // 窗口刚变过，这一帧一定要画
    public func metalDisplayLink(_ l: CAMetalDisplayLink, needsUpdate u: CAMetalDisplayLink.Update) {
        let t0 = CACurrentMediaTime(), when = u.targetPresentationTimestamp; Tape.beat(u.targetTimestamp, when, ask, t0)
        gate.lock(); let gap = last.map { when - $0 } ?? 0, step = steps > 0; if held && !step || size.width <= 0 { last = nil; let still = fresh; if !still || size.width <= 0 { gate.unlock(); return } }
        let dt = held ? (step ? 1.0 / 30 : 0) : max(0, min(0.1, gap)) * pace; if step { steps -= 1 }; last = held ? nil : when; note(gap)
        let room = here; coach?.step(dt); room.step(dt, size: size); begin(); let t1 = CACurrentMediaTime(), p = room.body.pose, t2 = CACurrentMediaTime(); room.sink(p, dt: dt); fresh = false
        canvas.prepare(Stage.pieces(room.world, hour: room.hour, cat: room.body.x, dent: room.dent, open: room.open, place: room.place), room.camera, room.body.life.plan, p, scale: scale)
        let new = swapped; swapped = false; let want = Tape.fix ?? Float(coach != nil ? 60 : room.rate); gate.unlock(); if want != ask { ask = want; l.preferredFrameRateRange = CAFrameRateRange(minimum: min(want, 30), maximum: want, preferred: want) }
        let t3 = CACurrentMediaTime()
        let first = new; u.drawable.addPresentedHandler { [weak self] d in self?.lit(d.presentedTime, when); if first { DispatchQueue.main.async { self?.lift() } } }; canvas.draw(u.drawable); let t4 = CACurrentMediaTime(); Tape.end(true)
        gate.lock(); func mean(_ a: inout Double, _ b: Double) { a += (b * 1000 - a) * 0.02 }; mean(&cost.think, t1 - t0); mean(&cost.pose, t2 - t1); mean(&cost.stage, t3 - t2); mean(&cost.cat, t4 - t3); gate.unlock() }

    // ---------- 对账：说好什么时候亮，到底什么时候亮 ----------
    private var beat = 0, shown = 0, worst = 0.0, late = 0
    private func note(_ gap: Double) { beat += 1; worst = max(worst, gap * 1000); if gap > 1.5 / Double(ask) { late += 1 } }
    private func lit(_ t: Double, _ due: Double) { Tape.lit(t, due); guard t > 0 else { return }; gate.lock(); shown += 1; if t - due > 0.012 { late += 1 }; gate.unlock() }
    /// 上回问过以后：算了几拍、亮了几帧、两拍最多隔多少毫秒、几次没按说好的时候亮
    public func report() -> (beat: Int, shown: Int, worst: Double, late: Int) { sync { defer { beat = 0; shown = 0; worst = 0; late = 0 }; return (beat, shown, worst, late) } }
}

/// 量掉帧用的带子，一拍一行：这拍的截止、该亮的时刻、频率、开始算、画没画、算完、真亮的时刻。PIX_TAPE=文件 才记；PIX_RATE=60 固定节拍
public enum Tape {
    static let on = ProcessInfo.processInfo.environment["PIX_TAPE"], fix = ProcessInfo.processInfo.environment["PIX_RATE"].flatMap(Float.init)
    nonisolated(unsafe) private static var rows: [[Double]] = []; private static let lock = NSLock()
    static func beat(_ t: Double, _ due: Double, _ r: Float, _ from: Double) { if on != nil { lock.withLock { rows.append([t, due, Double(r), from, 0, 0, 0]) } } }
    static func end(_ drew: Bool) { if on != nil { lock.withLock { rows[rows.count - 1][4] = drew ? 1 : 0; rows[rows.count - 1][5] = CACurrentMediaTime() } } }
    static func lit(_ t: Double, _ due: Double) { if on != nil { lock.withLock { if let i = rows.lastIndex(where: { $0[1] == due }) { rows[i][6] = t } } } }
    public static func save() { guard let on else { return }; try? lock.withLock { rows.map { $0.map { String(format: "%.5f", $0) }.joined(separator: " ") }.joined(separator: "\n") }.write(toFile: on, atomically: true, encoding: .utf8) }
}

#if os(iOS)
public final class RoomView: UIView {
    let player: Player
    public init(_ p: Player) { player = p; super.init(frame: .zero); layer.addSublayer(p.root); isMultipleTouchEnabled = false; p.rest(false) }
    required init?(coder: NSCoder) { fatalError() }
    public override func layoutSubviews() { player.layout(bounds, Double(traitCollection.displayScale)) }
    public func pause(_ on: Bool) { player.rest(on) }
    public override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) { if let q = t.first { player.down(q.location(in: self), q.timestamp) } }
    public override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) { if let q = t.first { player.move(q.location(in: self), q.timestamp) } }
    public override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) { if let q = t.first { player.up(q.timestamp) } }
    public override func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) { if let q = t.first { player.up(q.timestamp, lost: true) } }
}
#else
public final class RoomView: NSView {
    let player: Player
    public init(_ p: Player) { player = p; super.init(frame: .zero); wantsLayer = true; layer!.addSublayer(p.root) }
    required init?(coder: NSCoder) { fatalError() }
    public override var isFlipped: Bool { true }
    /// 窗口被挡住就歇着，露出来再接着
    private func seen() { player.rest(!(window?.occlusionState.contains(.visible) ?? false)) }
    public override func viewDidMoveToWindow() { NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.seen() } }; seen() }
    public override func layout() { super.layout(); player.layout(bounds, Double(window?.backingScaleFactor ?? 2)) }
    private func at(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }
    /// 桌面上：按住他顺着身子摸是摸，往上一拉或拉远了就是提起来，窗口跟着鼠标走。松手以后窗口收回屏幕里，地盘往回挪同样多，他还在你放下的地方
    private var grab: (at: CGPoint, up: Bool)?
    public var pointer: () -> CGPoint = { NSEvent.mouseLocation }
    public var placed: (CGPoint) -> Void = { _ in }
    public override func mouseDown(with e: NSEvent) { let p = at(e); grab = player.room.open && player.pick(p) == .cat ? (e.locationInWindow, false) : nil; player.down(p, e.timestamp) }
    public override func mouseDragged(with e: NSEvent) {
        guard let g = grab, let w = window else { return player.move(at(e), e.timestamp) }; let m = pointer(), d = CGPoint(x: m.x - w.frame.minX - g.at.x, y: m.y - w.frame.minY - g.at.y)
        if !g.up { if d.y > 24 || abs(d.y) > 40 || abs(d.x) > 90 { grab!.up = true; player.up(e.timestamp, lost: true); player.sync { player.room.lift(true) } } else { return player.move(at(e), e.timestamp) } }
        w.setFrameOrigin(NSPoint(x: w.frame.minX + d.x, y: w.frame.minY + d.y)) }
    public override func mouseUp(with e: NSEvent) {
        guard let g = grab, g.up, let w = window else { grab = nil; return player.up(e.timestamp) }; grab = nil; let m = pointer(), f = w.frame
        let s = (NSScreen.screens.first { $0.frame.contains(m) } ?? NSScreen.main!).visibleFrame, x = max(s.minX, min(s.maxX - f.width, f.minX)), y = max(s.minY, min(s.maxY - f.height, f.minY))
        player.sync { player.room.fence(player.room.world.left + (x - f.minX) / player.room.camera.k); player.room.lift(false) }; w.setFrameOrigin(NSPoint(x: x, y: y)); placed(CGPoint(x: x, y: y)) }
}
#endif
