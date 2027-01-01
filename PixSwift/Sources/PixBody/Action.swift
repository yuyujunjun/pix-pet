// 动作表里的一行长什么样。每个字段什么意思写在 Actions.swift 开头，表也在那里。没写的字段就是 nil / false
import Foundation
/// 够得着的范围：前后 d [近, 远]、高低 h [低, 高]
struct Span { var d: [Double], h: [Double] }
/// 用什么够、够得着多大一块；有的姿势另有一段（JS 的 a.can[pose] || a.can 写成 can[pose]）
struct Can { var part: String, d: [Double], h: [Double], turn = 0.0, poses: [String: Span] = [:]
    subscript(_ pose: String?) -> Span { pose.flatMap { poses[$0] } ?? Span(d: d, h: h) } }
struct Action {
    var name = "", from: [String]?, dur = 0.0, phase: [Double] = [], lock: [[Double]] = [], enter: Double?, early: Double?
    /// 三种做法，每行有其一：run / path / need（legs、call 另说）
    var run: ((Plan, Ask, Double) -> Double?)? // 只有 over 的行返回做几秒，nil 就用 dur；其余的返回值没人看，一律 nil
    var path: ((Plan, Tracks, Double, Ask) -> Double)?
    var need: [String]?, route: String?, play: [String: (Plan) -> Void]?, still: ((Plan) -> Void)?, same: String?, atNook: ((Plan) -> Void)?, end: String?, sit: String?
    var legs = false, calls = false, call: String? // calls：这一行是应一声（JS 的 'call' in row）；call 指定怎么应，nil 由身体看着办
    var live = false, over = false, reply = false, fixed = false, dozeOff = false, nap = false, flow = false, gaits = false, must = false, away = false, limp = false
    var target: String?, near: Double?, can: Can?, needs: String?, reach: [Double]?, spot: Double?, ball = false, leaps = false, hugs = false, holds: Double?
    var tells = false, keeps = false, sure = false, rush: [(gait: String, far: Double)]?, edge: [Double]?, to: String?, lip = false
    var low: String?, other: String?, inNook: String?, roomy = false, ground = false
    var hand: ((Ask) -> String)?
    var effort = 0.0, sec: Double?
    /// 做一遍多久；没写的按时长
    var long: Double { sec ?? (dur > 0 ? dur : 3) }
    /// 能拿来干什么。大脑只说目的，凡是写了这个目的的都算一个办法：新动作在自己这行写上，就会被用到
    var aims: [String] = []
}
