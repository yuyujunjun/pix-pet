// 身体语言：看他在做什么、想要什么，决定耳朵、尾巴、瞳孔怎么摆。只管样子，不影响他做什么
import Foundation
import PixBody
import PixCore

/// ear 0 朝前，负数更竖，.5 转向两边，1 贴平；tip 尾尖勾动；lash 整条甩；out 坐趴时尾巴放开；eye 瞪圆；wide 瞳孔在光线之上再放大多少
private struct Look { var ear = 0.0, tip = 0.0, lash = 0.0, out = 0.0, eye = 0.0, wide = 0.0 }
private let WANT: [Need: Look] = [
    .safe: Look(ear: 0.75, eye: 1, wide: 0.6), .space: Look(ear: 0.5, lash: 1),
    .rest: Look(ear: 0.1), .sleep: Look(ear: 0.1), .clean: Look(ear: 0.1), .curious: Look(ear: -0.15, wide: 0.2), .love: Look(ear: 0, tip: 0.35, wide: 0.2), .fun: Look(ear: -0.15, tip: 0.6, out: 1, wide: 0.25),
    .food: Look(ear: -0.15, tip: 0.5, wide: 0.3),
]
/// 饿得急得不行时
private let URGENT = Look(ear: -0.15, tip: 1, eye: 1, wide: 0.7)
/// 这几个动作自己就说明问题，不看想要什么
private let DOING: [String: Look] = ["pet": Look(ear: 0.25, tip: 0.15), "ambush": Look(ear: -0.15, tip: 1, eye: 1, wide: 0.5), "playPounce": Look(ear: 0.8, lash: 0.3, eye: 1, wide: 1), "bat": Look(ear: 0.8, lash: 0.3, wide: 0.4), "batHook": Look(ear: 0.8, lash: 0.3, wide: 0.4), "zoom": Look(ear: 0.7, eye: 1, wide: 0.6)]
/// 光越亮瞳孔越窄：-1 竖椭圆，0 平常的圆，1 放满
private let CURVE: [(light: Double, pup: Double)] = [(0, 0.4), (0.1, 0.3), (0.3, 0), (0.45, -0.3), (0.6, -0.75), (1, -1)]
private func pupil(_ l: Double) -> Double { let i = max(1, CURVE.firstIndex { l <= $0.light } ?? 1), a = CURVE[i - 1], b = CURVE[i]; return a.pup + (b.pup - a.pup) * (l - a.light) / (b.light - a.light) }

/// side 声音在哪边：1 前面，-1 后面，0 没有。听着的那只耳朵转向两边，另一只照旧
func face(_ need: Need?, hurry: Double, _ doing: String?, light: Double, asleep: Bool, side: Double) -> Signs {
    let w = need.flatMap { WANT[$0] } ?? Look(), s = asleep ? WANT[.rest]! : doing.flatMap { DOING[$0] } ?? (hurry > 0.5 && need == .food ? URGENT : w), base = asleep ? 0 : pupil(light)
    var o = Signs(); o.sign = doing == "pet" ? "content" : need?.rawValue ?? ""; o.a = side > 0 ? 1.15 : s.ear; o.b = side < 0 ? 1.15 : s.ear; o.tip = s.tip; o.lash = s.lash; o.out = s.out; o.eye = s.eye
    o.pup = ((base + (1 - base) * s.wide) * 50 + 0.5).rounded(.down) / 50; o.own = doing.map { $0.hasPrefix("wash") || $0.contains("scratch") } ?? false
    return o
}
