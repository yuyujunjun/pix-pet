// 你的耳朵：世界报一次响动（谁、碰了什么、怎么响、多大劲），这里把它放出来。全是真录音（Cat/voice/sfx/来源.md），这里只管挑哪段、多响、多闷。
// 东西不用配音，只写自己是什么材质（Things.swift 的 stuff）。录音都剪成一样响，真放多响看东西多重、使多大劲；最后全过同一间屋子（room），听着才在一处
import AVFoundation
import Foundation
import PixCore

private let RATE = 44100.0
/// 材质。take 是它自己碰到东西时的录音；heavy 多重：一次碰撞只响一种声音，谁轻响谁；soft 软不软：碰在软的上面就闷；paws 猫落在它上面的声音
struct Stuff { var take: String, heavy: Double, soft = 0.0, paws = "land" }
let STUFF: [String: Stuff] = ["biscuit": Stuff(take: "crumb", heavy: 1), "paper": Stuff(take: "paper", heavy: 2), "cloth": Stuff(take: "cloth", heavy: 3, soft: 0.8, paws: "cloth"), "rubber": Stuff(take: "ball", heavy: 4), "ceramic": Stuff(take: "bowl", heavy: 5),
    "card": Stuff(take: "card", heavy: 6, soft: 0.3, paws: "card"), "rope": Stuff(take: "claw", heavy: 7, soft: 0.5), "wood": Stuff(take: "knock", heavy: 8), "carpet": Stuff(take: "land", heavy: 9, soft: 0.7), "floor": Stuff(take: "knock", heavy: 10), "fur": Stuff(take: "land", heavy: 20, soft: 0.5)]
/// 有名字的响法直接对上一堆录音：（哪一堆，多响）。加一种响法就是加一行
private let HOW: [String: (String, Double)] = ["lap": ("lap", 0.5), "bite": ("bite", 0.5), "claw": ("claw", 0.6), "rustle": ("rustle", 0.45), "meow": ("food", 1.1), "trill": ("trill", 0.5), "chatter": ("chitter", 0.4), "open": ("open", 0.7), "shut": ("shut", 0.8)]

/// 世界里的一样东西，只会听。放声音的机器没响动时自己停掉，不费电
public final class Ear: Thing {
    public var mute = false { didSet { if mute { stop() } } }
    public private(set) var heard = 0
    /// 上一次放声音怎么样，查没声音时看
    public private(set) var state = "还没放过"
    /// 猫在哪：远的轻一点，偏哪边就从哪边出来
    public var center = 3000.0
    private let engine = AVAudioEngine(), format = AVAudioFormat(standardFormatWithSampleRate: RATE, channels: 1)!, work = DispatchQueue(label: "pix.sound", qos: .userInitiated)
    private let own = AVAudioPlayerNode() // 他自己的叫声是在真房间里录的，还带着一点回声，这条路少加
    private var players: [AVAudioPlayerNode] = [], next = 0, bank: [String: [[Float]]] = [:], last: [String: Int] = [:], quiet = 0.0, breath = 0
    public init() { super.init("ear", "你的耳朵", "floor") }
    /// 准备好放声音的机器和录音。dir 里是皮克斯自己的叫声（tools/dry.py 去过回声，原录音是同名的 mp3），dir/sfx 里是别的，按“名字-几.wav”归堆
    public func open(_ dir: URL) { work.async { [self] in
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers) // 跟着静音键走，不打断你在听的歌
        #endif
        for _ in 0..<8 { let p = AVAudioPlayerNode(); engine.attach(p); players.append(p) }; Self.room(engine, players, format); engine.attach(own); Self.room(engine, [own], format, wet: 9)
        let all = { (d: URL) in ((try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: nil)) ?? []).sorted { $0.path < $1.path } }
        for u in all(dir) where u.pathExtension == "wav" { if let q = read(u) { bank["food", default: []].append(q) } }
        for u in all(dir.appendingPathComponent("sfx")) where u.pathExtension == "wav" { if let q = read(u) { bank[String(u.lastPathComponent.prefix { $0 != "-" }), default: []].append(q) } } } }
    /// 同一间屋子：所有声音先混到一起，再一起去掉贴着话筒的尖和轰，一起带上小房间的回声
    public static func room(_ e: AVAudioEngine, _ from: [AVAudioPlayerNode], _ f: AVAudioFormat, wet: Float = 24) {
        let mix = AVAudioMixerNode(), eq = AVAudioUnitEQ(numberOfBands: 2), air = AVAudioUnitReverb(); for n in [mix, eq, air] as [AVAudioNode] { e.attach(n) }
        eq.bands[0].filterType = .highShelf; eq.bands[0].frequency = 3500; eq.bands[0].gain = -7; eq.bands[0].bypass = false; eq.bands[1].filterType = .highPass; eq.bands[1].frequency = 80; eq.bands[1].bypass = false
        air.loadFactoryPreset(.mediumRoom); air.wetDryMix = wet
        for p in from { e.connect(p, to: mix, format: f) }; let two = AVAudioFormat(standardFormatWithSampleRate: f.sampleRate, channels: 2)!; e.connect(mix, to: eq, format: two); e.connect(eq, to: air, format: two); e.connect(air, to: e.mainMixerNode, format: two) }
    /// 试听用：每响一下交出去（世界时间，声音，偏哪边）
    public var tape: ((Double, [Float], Double) -> Void)?
    private func read(_ u: URL) -> [Float]? {
        guard let f = try? AVAudioFile(forReading: u), let raw = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)), (try? f.read(into: raw)) != nil, let c = AVAudioConverter(from: f.processingFormat, to: format), let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(Double(f.length) * RATE / f.processingFormat.sampleRate) + 4096) else { return nil }
        var given = false; c.convert(to: out, error: nil) { _, s in if given { s.pointee = .endOfStream; return nil }; given = true; s.pointee = .haveData; return raw }; return out.frameLength > 0 ? Array(UnsafeBufferPointer(start: out.floatChannelData![0], count: Int(out.frameLength))) : nil }
    public func stop() { work.async { [self] in for p in players + [own] { p.stop() }; engine.stop() } }
    public override func hear(_ thing: Thing, _ loud: Double, _ t: Double, how: String, on: Thing?, stuff: String?, long: Double?) {
        heard += 1; if mute || (players.isEmpty && tape == nil) { return }; let d = (thing.x ?? center) - center, k = pow(loud, 0.65) / (1 + abs(d) / 2500), pan = max(-0.7, min(0.7, d / 2500)), floor = STUFF["floor"]! // 轻的也听得见，但比重的明显小
        let how = how == "swing" ? thing.open == true ? "open" : "shut" : how, a = STUFF[stuff ?? thing.stuff] ?? floor, b = on.flatMap { STUFF[$0.stuff] } ?? floor, long = long ?? 0
        work.async { [self] in let s = make(how, k, a, b, long); if let tape { tape(t, s, pan); return }; guard !s.isEmpty, let q = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(s.count)) else { return }
            q.frameLength = q.frameCapacity; s.withUnsafeBufferPointer { q.floatChannelData![0].update(from: $0.baseAddress!, count: s.count) }; play(q, pan, dry: how == "meow") } }
    /// 试听用：某种响法的整段声音
    public func sample(_ how: String, _ a: String, _ b: String, _ k: Double = 0.7) -> [Float] { work.sync { make(how, k, STUFF[a]!, STUFF[b]!, 1) } }
    private func make(_ how: String, _ k: Double, _ a: Stuff, _ b: Stuff, _ long: Double) -> [Float] { var out: [Float] = []
        if how == "purr" { if let q = bank["purr"]?.first { let n = Int(1.25 * RATE), m = Int(0.1 * RATE); out = (0..<n).map { q[(breath + $0) % q.count] * Float(0.9 * k * min(1, Double($0) / Double(m), Double(n - $0) / Double(m))) }; breath = (breath + n - m) % q.count } } // 接着上一口气往下放，头尾叠着
        else if let (name, v) = HOW[how] { lay(&out, name, v * k, long: how == "meow" ? long : nil); if how == "chatter" { for i in 1..<max(2, Int(long / 0.3)) { lay(&out, name, v * k * 0.8, at: Double(i) * 0.3) } } } // 盯着飞虫一声接一声
        else if how == "hit" { let (q, o) = a.heavy < b.heavy ? (a, b) : (b, a); lay(&out, o.take == "land" && o.heavy == 20 && a.heavy == 20 ? q.paws : q.take, 1.6 * k * (0.25 + 0.75 * min(1, q.heavy / 8)) * (1 - 0.4 * o.soft), dull: 20000 * pow(0.08, o.soft * (a.heavy == 20 ? 0 : 1) + (a.heavy == 20 ? q.soft : 0))) } // 猫是动的那个就是他落地
        return out.map { tanh($0) } } // 几样一起响也不爆音
    /// 叠一段录音上去。不连着放同一段，音高每回差一点点；dull 高过多少就闷掉
    private func lay(_ out: inout [Float], _ name: String, _ gain: Double, at: Double = 0, dull: Double = 20000, long: Double? = nil, pick: Int? = nil) {
        guard gain > 0.01, let all = bank[name], !all.isEmpty else { return }; let others = all.indices.filter { all.count < 2 || $0 != last[name] }
        let i = pick ?? long.map { l in others.min { abs(Double(all[$0].count) / RATE - l) < abs(Double(all[$1].count) / RATE - l) }! } ?? others.randomElement()!; last[name] = i
        let q = all[i], rate = Double.random(in: 0.95...1.05), n = Int(Double(q.count - 1) / rate), i0 = Int(at * RATE), c = Float(1 - exp(-2 * .pi * min(dull, 20000) / RATE)), cut = long.map { $0 < Double(n) / RATE - 0.1 ? $0 : .infinity } ?? .infinity; if out.count < i0 + n { out += [Float](repeating: 0, count: i0 + n - out.count) }
        var y1: Float = 0, y2: Float = 0; for j in 0..<n { let p = Double(j) * rate, d = Int(p), u = Double(j) / RATE, v = q[d] + (q[min(q.count - 1, d + 1)] - q[d]) * Float(p - Double(d)); y1 += c * (v - y1); y2 += c * (y1 - y2); out[i0 + j] += (dull < 20000 ? y2 : v) * Float(gain * (u > cut ? exp(-(u - cut) / 0.05) : 1)) } }
    private func play(_ q: AVAudioPCMBuffer, _ pan: Double, dry: Bool) {
        if !engine.isRunning { do { try engine.start() } catch { state = "开不了：\(error.localizedDescription)"; return } }; state = "放过"
        let p = dry ? own : players[next]; if !dry { next = (next + 1) % players.count }; p.pan = Float(pan); p.scheduleBuffer(q, at: nil, options: .interrupts); p.play()
        let end = ProcessInfo.processInfo.systemUptime + Double(q.frameLength) / RATE + 4; quiet = max(quiet, end); work.asyncAfter(deadline: .now() + (end - ProcessInfo.processInfo.systemUptime) + 0.1) { [self] in if engine.isRunning, ProcessInfo.processInfo.systemUptime >= quiet { for p in players + [own] { p.stop() }; engine.stop() } } // 四秒没响动就关掉
    }
}
