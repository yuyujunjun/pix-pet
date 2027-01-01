// Mac 桌宠：同一只猫、同一套东西，住在屏幕最下面一条。窗口透明，鼠标只在碰得到他或玩具时才归他，别处照样点得到后面
import AppKit
import PixRoom
let app = NSApplication.shared; app.setActivationPolicy(.accessory)
let env = ProcessInfo.processInfo.environment
let home = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let voices = Bundle.main.resourceURL.map { $0.appendingPathComponent("voice") }.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil } ?? home.appendingPathComponent("Cat/voice")
let kept = env["PIX_KEPT"].map { URL(fileURLWithPath: $0) } ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Pix/desk.json"); try? FileManager.default.createDirectory(at: kept.deletingLastPathComponent(), withIntermediateDirectories: true)
/// 记着的几样：多大（一个房间单位几点）、出不出声、摆不摆窝和水碗
let memo = UserDefaults(suiteName: "local.xjt.PixDesk")!; memo.register(defaults: ["size": 0.16, "sound": false, "home": false, "roam": false])
let unit = memo.double(forKey: "size"), full = NSScreen.screens.first?.visibleFrame.width ?? 1512, wide = min(full, memo.bool(forKey: "roam") ? full : unit * ((memo.bool(forKey: "home") ? 6240 : 3600) + 2 * Camera.rim)), high = 900 * unit
let room = Room((try? Data(contentsOf: kept)).flatMap { try? JSONDecoder().decode(Room.Save.self, from: $0) }, voices: voices, few: Set(["ball", "mouse", "butterfly", "spot", "you"] + (memo.bool(forKey: "home") ? ["bed", "water"] : [])), right: wide / unit - 2 * Camera.rim); room.ear.mute = !memo.bool(forKey: "sound")
// 看图用：desk snap 目录 —— 每过二十秒存一张他在桌面上的样子
if CommandLine.arguments.count > 2, CommandLine.arguments[1] == "snap" { let lens = Lens(room); room.ear.mute = true; room.clock = 14
    for i in 0..<8 { for _ in 0..<600 { room.step(1.0 / 30, size: CGSize(width: wide, height: high)) }; let c = room.camera, g = NSBitmapImageRep(cgImage: lens.shoot(CGRect(x: c.left, y: c.top, width: c.w, height: c.h), px: c.k)); try? g.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: CommandLine.arguments[2] + "/d\(i).png")); print(i, room.note, Int(room.body.x)) }; exit(0) }
let player = Player(room), window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false), stage = RoomView(player)
window.isOpaque = false; window.backgroundColor = .clear; window.hasShadow = false; window.level = .floating; window.ignoresMouseEvents = true; window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]; window.contentView = stage
/// 他的地盘：上回放在哪就在哪，没放过就在右下角。换了屏幕就收回屏幕里
@MainActor func settle() { let p = (memo.array(forKey: "spot") as? [Double]).map { CGPoint(x: $0[0], y: $0[1]) }; guard let s = p.flatMap({ q in NSScreen.screens.first { $0.frame.contains(CGPoint(x: q.x + wide / 2, y: q.y + 20)) } }) ?? NSScreen.screens.first else { return }; let f = s.visibleFrame
    window.setFrame(NSRect(x: max(f.minX, min(f.maxX - wide, p?.x ?? f.maxX)), y: max(f.minY, min(f.maxY - high, p?.y ?? f.minY)), width: wide, height: high), display: true) }
// 试提放：desk drag —— 窗口不露面，假的鼠标按住他、摸两下、拉走、松手，看他落在哪
if CommandLine.arguments.dropFirst().first == "drag" { MainActor.assumeIsolated { settle(); let f = NSScreen.screens[0].visibleFrame; room.ear.mute = true
    func fire(_ t: NSEvent.EventType, _ q: CGPoint) { stage.pointer = { q }; let e = NSEvent.mouseEvent(with: t, location: window.convertPoint(fromScreen: q), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!; t == .leftMouseDown ? stage.mouseDown(with: e) : t == .leftMouseUp ? stage.mouseUp(with: e) : stage.mouseDragged(with: e) }
    func beat(_ s: Double) { player.sync { for _ in 0..<Int(s * 30) { room.step(1.0 / 30, size: CGSize(width: wide, height: high)) } } }
    func him() -> CGPoint { let c = room.camera; return CGPoint(x: window.frame.minX + (room.body.x - c.left) * c.k, y: window.frame.maxY - (760 - 130 - c.top) * c.k) }
    beat(3); for (n, to) in [("中间", CGPoint(x: f.midX, y: f.midY)), ("左上角", CGPoint(x: f.minX + 5, y: f.maxY - 5)), ("右边", CGPoint(x: f.maxX - 5, y: f.midY)), ("右下角", CGPoint(x: f.maxX - 5, y: f.minY + 5)), ("只是摸", .zero)] {
        let a = him(); guard player.pick(stage.convert(window.convertPoint(fromScreen: a), from: nil)) == .cat else { print(n, "没按到他，底下是", player.pick(stage.convert(window.convertPoint(fromScreen: a), from: nil)), room.note); beat(5); continue }
        fire(.leftMouseDown, a); if to == .zero { for i in 1...8 { fire(.leftMouseDragged, CGPoint(x: a.x + Double(i % 3) * 8, y: a.y)) }; beat(0.3); print(n, room.note); fire(.leftMouseUp, a); continue }
        for i in 1...20 { fire(.leftMouseDragged, CGPoint(x: a.x + (to.x - a.x) * Double(i) / 20, y: a.y + (to.y - a.y) * Double(i) / 20)); beat(0.1) }; let held = room.note, h = him(); fire(.leftMouseUp, to); let w = window.frame; beat(0.1); let d = him()
        print(n, "松手前", held, "离鼠标 \(Int(h.x - to.x)),\(Int(h.y - to.y))；松手后", room.note, "离鼠标 \(Int(d.x - to.x)),\(Int(d.y - to.y))；窗口全在屏幕里", f.contains(w), Int(w.minX), Int(w.minY)); beat(20); print("   二十秒后", room.note, "在地盘里", room.body.x > room.world.left && room.body.x < room.world.right) } }; exit(0) }
stage.placed = { memo.set([Double($0.x), Double($0.y)], forKey: "spot") }
MainActor.assumeIsolated { settle() }; window.orderFrontRegardless(); NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { settle() } }

/// 菜单：给他一样东西、静音、几条规矩、退出
@MainActor final class Menu: NSObject, NSMenuDelegate, NSApplicationDelegate {
    let bar = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    override init() { super.init(); bar.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "皮克斯"); let m = NSMenu(); m.delegate = self; bar.menu = m }
    private func row(_ m: NSMenu, _ t: String, _ on: Bool = false, _ f: Selector, _ id: String? = nil) { let i = m.addItem(withTitle: t, action: f, keyEquivalent: ""); i.target = self; i.state = on ? .on : .off; i.representedObject = id }
    func menuNeedsUpdate(_ m: NSMenu) { m.removeAllItems(); for q in Room.shelf { row(m, q.name, false, #selector(give), q.kind) }; m.addItem(.separator())
        let (mute, quiet) = player.sync { (room.ear.mute, room.cat.quiet) }; row(m, "出声", !mute, #selector(hush)); row(m, "安静点", quiet, #selector(calm)); row(m, "满屏走", memo.bool(forKey: "roam"), #selector(far)); row(m, "摆上窝和水碗", memo.bool(forKey: "home"), #selector(nest)); for (t, k) in [("小", "0.16"), ("中", "0.2"), ("大", "0.27")] { row(m, "大小：" + t, unit == Double(k), #selector(grow), k) }; m.addItem(.separator()); row(m, "退出", false, #selector(quit)) }
    @objc func give(_ i: NSMenuItem) { player.give(i.representedObject as! String, mouse(), ProcessInfo.processInfo.systemUptime) }
    @objc func hush() { memo.set(player.sync { room.ear.mute.toggle(); return !room.ear.mute }, forKey: "sound") }
    @objc func far() { memo.set(!memo.bool(forKey: "roam"), forKey: "roam"); again() }
    @objc func nest() { memo.set(!memo.bool(forKey: "home"), forKey: "home"); again() }
    @objc func grow(_ i: NSMenuItem) { memo.set(Double(i.representedObject as! String)!, forKey: "size"); again() }
    /// 换大小、换摆设：存好，重开一次
    private func again() { keep(); let p = Process(); p.executableURL = Bundle.main.executableURL; try? p.run(); app.terminate(nil) }
    @objc func calm() { player.sync { room.cat.quiet.toggle() } }
    @objc func quit() { app.terminate(nil) }
    func applicationWillTerminate(_ n: Notification) { keep() }
}
@MainActor func mouse() -> CGPoint { stage.convert(window.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil) }
@MainActor func keep() { try? player.sync { room.save() }?.write(to: kept) }
let menu = MainActor.assumeIsolated { Menu() }; app.delegate = menu
/// 鼠标在不在他身上，一秒看十次；手里拿着东西时跟紧一点。鼠标没动就不问
var last = CGPoint.zero
Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { _ in MainActor.assumeIsolated { let p = mouse(), full = player.full; if p == last { return }; last = p
    if full, NSEvent.pressedMouseButtons == 0 { player.move(p, ProcessInfo.processInfo.systemUptime) }
    let mine = full || stage.bounds.contains(p) && player.pick(p).live; if window.ignoresMouseEvents == mine { window.ignoresMouseEvents = !mine } } }
Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in MainActor.assumeIsolated { keep() } }
app.run()
