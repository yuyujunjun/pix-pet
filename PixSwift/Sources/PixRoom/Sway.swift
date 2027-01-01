import Foundation
/// 手机当逗猫棒的杆子：你蹲下、站起、往两边迈，羽毛就跟着低、高、左、右。
/// 只有加速度可用，积两次分会越飘越远，所以每一步都慢慢忘掉旧的：停住不动，羽毛自己回到中间
public struct Sway {
    private struct Axis { var slow = 0.0, v = 0.0, p = 0.0
        mutating func add(_ a: Double, _ dt: Double) { slow += (a - slow) * dt / 3; v += (a - slow) * dt; v -= v * dt / 1.6; p += v * dt; p -= p * dt / 1.6 } }
    private var up = Axis(), side = Axis(); public private(set) var still = 0.0 // 多少秒没怎么动了
    public init() {}
    /// 往上、往右的加速度，米每二次方秒，不含重力。给出羽毛离中间往右、往上多少（屋里的单位）
    public mutating func feel(up a: Double, side b: Double, _ dt: Double) -> (x: Double, h: Double) {
        let dt = min(dt, 0.1); up.add(a, dt); side.add(b, dt); still = abs(up.v) + abs(side.v) > 0.12 ? 0 : still + dt
        func soft(_ v: Double, _ most: Double) -> Double { most * tanh(v / most) } // 动得再猛也不甩出画面
        return (soft(side.p * 1500, 420), soft(up.p * 1500, 330)) }
}
