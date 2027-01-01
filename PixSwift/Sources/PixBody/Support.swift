// 各动作文件共用的小东西：真假判断、选项、临时约定
import Foundation
let GRAV = 8 * 145 / (0.58 * 0.58) // 每秒每秒多少单位，所有的跳都用它
func truthy(_ x: Double) -> Bool { x != 0 && !x.isNaN }
func truthy(_ x: Double?) -> Bool { x.map { truthy($0) } ?? false }
func truthy(_ x: Int) -> Bool { x != 0 }
func truthy(_ x: Bool) -> Bool { x }
func truthy(_ x: String) -> Bool { !x.isEmpty }
func truthy<T>(_ x: T?) -> Bool { x != nil }
/// JS 的 a || b
func or(_ a: Double, _ b: Double) -> Double { truthy(a) ? a : b }
func or(_ a: Double?, _ b: Double) -> Double { truthy(a) ? a! : b }
func or<T>(_ a: T?, _ b: T) -> T { a ?? b }
/// 几段关键帧接成一段（写成 a + b + c 编译器推得太慢）
func join(_ l: [[Double]]...) -> [[Double]] { l.flatMap { $0 } }
func sq(_ x: Double) -> Double { x * x }

extension Foot { /// f[0] 是 "L"/"R"，f[1] 是 "F"/"H"
    subscript(_ i: Int) -> String { i == 0 ? (left ? "L" : "R") : (front ? "F" : "H") } }
extension Tracks { var keys: [Ch] { Array(Ch.allCases.prefix(Ch.tracks)) } }
extension Stance { var cmp: Double { self[.cmp] }; var hC: Double { self[.hC] }; var hP: Double { self[.hP] }; var headF: Double { self[.headF] }; var headU: Double { self[.headU] }; var sit: Double { self[.sit] }; var tail: Double { self[.tail] }; var tuck: Double { self[.tuck] } }
/// 姿势表：POSE["sit"]、POSE.stand
struct PoseTable { let t: [String: Stance]; subscript(_ n: String) -> Stance { t[n]! }; var stand: Stance { t["stand"]! }; var sit: Stance { t["sit"]! }; var lie: Stance { t["lie"]! }; func has(_ n: String) -> Bool { t[n] != nil } }

/// 一次动作的说法：冲着什么、多高、做多久。没写的就是 nil
struct Ask {
    var id: String?, at: Double?, up: Double?, h: Double?, top: Double?, z: Double?, r: Double?, side: Double?, on: String?, hold: Double?, times: Double?, style: String?, bursts: [[Double]]?, to: Double?, x: Double?
    var k: Double?, v: Double?, d: Double?, aside: Double?, fore: Double?, last: String?, face: Double?, pace: String?, end: String?, events: Double?, name: String?
    var deck: Deck?, nook: Nook?, toward: Deck?, wait: Double?, eye: Bool?, over: Double?, out: Bool?, kinds: [String?]?, haul: ((Double) -> Double?)?
    var keepEyes = false, fly = false, edge: Double?, clear: Double?, rim: Double?, lip: Lip?, exact = false, via = false, brake: Double?, away: Double?
    var exit: Double?, cut: Double?, from: Hot?, R: Double?, ear: Bool?, look: Double?, squint: Double?, push: Double?, amp: Double?, loom: Double?, peep: Bool?, hurry: Double?, hie: ((Double, Double) -> Bool)?, far: Double?, back: Double?, manner: Mod?
    var tongue: Double? // 嘴用哪一点去够（mouthAt）：1 舌面，0 嘴，-1 鼻尖；没写是 1
    var thing: Target?, ball = false, hot: Hot?, carry = false, cross = false // hot 带着速度起跳，carry 落地不停；cross 进出钻得进去的东西：nook 是进到哪，nil 就是出来（JS 里写了 nook 才算，没写是没有进出）
}
/// 面前那道沿：比脚下高多少，左右两头
struct Lip { var h: Double, x0: Double, x1: Double }
/// 会动的东西自己带的时刻，没有就 nil
struct Cues { var near: Double?, reach: Double?, gone: Double?, over: Double?, perch: [Double]?, land: [Double]? }
/// 要冲着做的那件东西：x 在哪（会滚的是停下的地方），y 它那一层多高，on 哪一层；pos 某一刻在画面上哪里
struct Target { var x: Double, y = 0.0, z: Double?, on: String?, h: Double?, r = 46.0, end = 1e9, cues = Cues(), pos: (Double) -> P2 }
/// JS 的 { ...q, 改几项 }
extension Ask { func with(_ f: (inout Ask) -> Void) -> Ask { var q = self; f(&q); return q } }
/// 跑动里一段接一段交出去的：此刻多快、步子走到哪一拍、已经离地的脚各自什么时候离的
struct Hot { var V: Double, phi: Double? = nil, lift: [Foot: Double]? = nil }
/// 动作和球的约定：什么时候碰、怎么推、叼着多久
struct WantBall { var a: Double, part = "paw", hits: [[Double]] = [], carry: [Double]? = nil, free: Double? = nil, launch: [Double]? = nil, empty: String? = nil, pin: [Double]? = nil, open: Double? = nil }
/// 接着要做的下一段
struct More { var `do`: String, miss: String? = nil, x: Double? = nil, grab: Double? = nil }
/// 冲着一件会动的东西：追（chase）、舔（sip）
final class Aimed { var id: String?, eye = false, out = 1.0, px = 0.0, x = 0.0, up = 0.0, h = 0.0, sy = 0.0, hx = 0.0, hy = 0.0, ox = 0.0, oh = 0.0, vx = 0.0, vh = 0.0, from: Aimed?, age: Double?, was = Lean() } // age 跟了多久，was 换手时剩下的那份（见 Crave）
/// 在意什么：画面上的一点，nil 是不知道在哪；you 是镜头外的你
struct Mind { var target: P2?, you = false, w = 0.0, glance = 0.0 }
/// 情态：由大脑给
struct Mood { var joy = 0.0, arousal = 0.4, sleepy = 0.0, doubt = 0.0, fear = 0.0, signs: Signs? = nil, face: (name: String, w: Double)? = nil }
/// 耳朵、尾巴、瞳孔该是什么样：由大脑的感受换算来（见 face），动作自带的让开
public struct Signs { public var sign = "calm", a = 0.0, b = 0.0, tip = 0.0, lash = 0.0, out = 0.0, pup = 0.0, eye = 0.0, puff = 0.0, own = false, drowsy = false; public init() {} }
struct Extra { var wantBall: WantBall?, chase: Aimed?, sip: Aimed?, more: More?, mind: Mind?, mood: Mood?, ds: Driver?, eyeOn: Look?, stK: String?, stI = 0, bend: (([Ask]) -> [Ask])? } // stK、stI：停着时现在是哪一类姿势的第几种样子（STAYS）；bend 走着去之前补上中间要拐的点，见 Life.turns
extension Plan {
    var wantBall: WantBall? { get { extra.wantBall } set { extra.wantBall = newValue } }
    var chase: Aimed? { get { extra.chase } set { extra.chase = newValue } }
    var sip: Aimed? { get { extra.sip } set { extra.sip = newValue } }
    var more: More? { get { extra.more } set { extra.more = newValue } }
    var mind: Mind? { get { extra.mind } set { extra.mind = newValue } }
    var ds: Driver? { get { extra.ds } set { extra.ds = newValue } }
    var eyeOn: Look? { get { extra.eyeOn } set { extra.eyeOn = newValue } }
    var stK: String? { get { extra.stK } set { extra.stK = newValue } }
    var stI: Int { get { extra.stI } set { extra.stI = newValue } }
    var mood: Mood? { get { extra.mood } set { extra.mood = newValue } }
}
