// 调试面板：点一个动作他就演一个，上面一直写着正在演什么。只画按钮，做事都在 Drill
import PixArt
import PixBody
import SwiftUI

public struct Bench: View {
    let player: Player; @Binding private var open: Bool; @State private var find = ""; @State private var loop = false; @State private var hurry = 0.5; @State private var high = 380.0; @State private var own = false
    public init(_ p: Player, _ open: Binding<Bool>) { player = p; _open = open }
    private var drill: Drill { player.drill }
    public var body: some View {
        HStack(spacing: 0) { Spacer(minLength: 0)
            if open { VStack(alignment: .trailing, spacing: 0) { Button("还给他自己") { open = false }.buttonStyle(.bordered).padding(10); panel }.frame(width: 330).background(Color(red: 1, green: 0.992, blue: 0.972)) } }
            .onChange(of: open) { _, on in player.sync { if on { drill.hold() } else { drill.free(); player.pace = 1; player.held = false } } }
            .foregroundStyle(Color(red: 0.2, green: 0.16, blue: 0.12)).environment(\.colorScheme, .light) }
    private var panel: some View {
        VStack(alignment: .leading, spacing: 8) {
            TimelineView(.periodic(from: .now, by: 0.1)) { _ in status }
            HStack { ForEach([(1.0, "原速"), (0.5, "半速"), (0.2, "慢放")], id: \.0) { r in Chip(r.1, player.pace == r.0) { player.sync { player.pace = r.0 }; loop = loop } }; Chip("暂停", player.held) { player.sync { player.held.toggle() } }; Chip("一帧", false) { player.sync { player.held = true }; player.nudge() } }
            HStack { Chip("循环", loop) { loop.toggle(); player.sync { drill.loop = loop } }; Chip("再来", false) { player.sync { drill.again() } }; ForEach([(0.1, "慢悠悠"), (0.5, "平常"), (1.0, "急")], id: \.0) { h in Chip(h.1, hurry == h.0) { hurry = h.0; player.sync { drill.hurry = h.0 } } } }
            HStack { Chip(own ? "零食高 \(Int(high))" : "零食高 自动", own) { own.toggle(); player.sync { drill.high = own ? high : nil } }; Slider(value: $high, in: 40...900).onChange(of: high) { _, v in own = true; player.sync { drill.high = v } } }
            TextField("找动作", text: $find).textFieldStyle(.roundedBorder)
            ScrollView { LazyVStack(alignment: .leading, spacing: 10) { ForEach(Drill.groups, id: \.name) { g in let ks = g.kinds.filter { find.isEmpty || Drill.title($0).contains(find) || $0.localizedCaseInsensitiveContains(find) }
                if !ks.isEmpty { Text(g.name).font(.footnote).foregroundStyle(.secondary); LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 6)], alignment: .leading, spacing: 6) { ForEach(ks, id: \.self) { k in Button { player.sync { drill.play(k) } } label: { Text(Drill.title(k)).font(.system(size: 13)).lineLimit(2).frame(maxWidth: .infinity, minHeight: 32).background(.white, in: .rect(cornerRadius: 8)).overlay(RoundedRectangle(cornerRadius: 8).stroke(.brown.opacity(0.3))) }.buttonStyle(.plain) } } } } }.padding(.bottom, 30) }
        }.padding([.horizontal, .bottom], 12) }
    private var status: some View { let (s, c) = player.sync { (drill.now, drill.clock) }
        return VStack(alignment: .leading, spacing: 4) { Text(s?.name ?? "点下面的动作").font(.headline)
            Text(s.map { "\($0.state)\($0.why.isEmpty ? "" : "：" + $0.why)　\(String(format: "%.1f", c.t)) 秒　\($0.kind)\($0.pre ? "，接着做 " + Drill.title(drill.key) : "")" } ?? " ").font(.caption).foregroundStyle(s?.state == "做不了" ? .red : .secondary)
            ProgressView(value: min(1, max(0, c.t / c.whole))) } }
}
/// 你给他定的几样规矩，随存档走。放在菜单或列表里都行
public struct Ways: View {
    let player: Player; @State private var turn = 0
    public init(_ p: Player) { player = p }
    private func on(_ get: @escaping () -> Bool, _ set: @escaping (Bool) -> Void) -> Binding<Bool> { Binding(get: { _ = turn; return player.sync(get) }, set: { v in player.sync { set(v) }; turn += 1 }) }
    public var body: some View { let r = player.room
        Toggle("安静点：少来找我", isOn: on({ r.cat.quiet }, { r.cat.quiet = $0 }))
        Toggle("脾气定住：喜好不再变", isOn: on({ r.cat.steady }, { r.cat.steady = $0 }))
        Toggle("回来时收拾好", isOn: on({ r.tidy }, { r.tidy = $0 }))
        Button("忘掉习惯", role: .destructive) { player.sync { r.cat.forget() } } }
}
/// 画出来的小图标
public struct Badge: View {
    private static let all: [String: CGImage] = Dictionary(uniqueKeysWithValues: (Place.allCases.map(\.rawValue) + ["bell"]).compactMap { n in Stage.badge(n).flatMap { a in let b = a.box, s = max(b.width, b.height) * 1.08
        return Canvas.image(a, b.insetBy(dx: (b.width - s) / 2, dy: (b.height - s) / 2), 120 / s).map { (n, $0) } } })
    let name: String; public init(_ n: String) { name = n }
    public var body: some View { if let q = Self.all[name] { Image(decorative: q, scale: 1).resizable().scaledToFit() } }
}
private struct Chip: View { let t: String, on: Bool, f: () -> Void; init(_ t: String, _ on: Bool, _ f: @escaping () -> Void) { self.t = t; self.on = on; self.f = f }
    var body: some View { Button(action: f) { Text(t).font(.system(size: 13)).padding(.horizontal, 9).padding(.vertical, 6).background(on ? Color(red: 0.18, green: 0.43, blue: 0.37) : .white, in: .rect(cornerRadius: 8)).foregroundStyle(on ? .white : .primary) }.buttonStyle(.plain) } }
