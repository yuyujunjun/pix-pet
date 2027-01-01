// 换房间：两间并排，中间隔一道门框，画面跟着手指走。松手时看滑了多远、多快，过去或者回来，带着手指的速度停住。
// 隔壁先是一张没有猫的图（猫只有一只），停稳以后换成真的那间，他从门那边跑进来
import Observation
import PixArt
import QuartzCore
import SwiftUI

@Observable public final class Slide: @unchecked Sendable {
    /// 此刻在哪间；正在去哪间；去了几成；两头没有房间时能拽开一点
    public private(set) var at = Place.home
    public private(set) var to: Place?
    public private(set) var part = 0.0
    public private(set) var pull = 0.0
    @ObservationIgnored private var side = 1.0
    @ObservationIgnored private var speed = 0.0
    @ObservationIgnored private var aim: Double?
    @ObservationIgnored private var last = 0.0
    @ObservationIgnored private var width = 1.0
    @ObservationIgnored private var link: CADisplayLink?
    /// 画面那边：把哪间挪到哪、备好隔壁的图、换成真的那间。都在主线程
    @ObservationIgnored var moved: () -> Void = {}
    @ObservationIgnored var open: (Place) -> Void = { _ in }
    @ObservationIgnored var arrive: (Place, Double) -> Void = { _, _ in }
    public var moving: Bool { to != nil || pull != 0 }
    /// 这间此刻离原位几个屏宽；nil 是看不见
    public func offset(_ p: Place) -> Double? { if p == at { return to == nil ? pull : -side * part }; return p == to ? side * (1 - part) : nil }
    var wide: Double { get { width } set { width = max(1, newValue) } }

    /// 手指横着走了多远
    public func follow(_ dx: Double) { settle(); let d = dx < 0 ? 1.0 : -1; if to == nil || side != d { side = d; to = at.next(Int(d)); if let to { open(to) } }
        part = to == nil ? 0 : min(1, abs(dx) / width); pull = to == nil ? dx / width * 0.18 : 0; moved() }
    /// 松手。v 是一秒几个点，往右为正
    public func release(_ v: Double) { guard moving else { return }; let u = -v * side / width; run(to != nil && (u > 0.9 || part > 0.38 && u > -0.5) ? 1 : 0, u) }
    /// 点了上面的小图，自己滑过去
    public func go(_ p: Place) { settle(); guard p != at else { return }; let all = Place.allCases; side = all.firstIndex(of: p)! > all.firstIndex(of: at)! ? 1 : -1; to = p; open(p); run(1, 0) }
    /// 不滑，直接在那间：从锁屏上的卡片点进来时用
    public func jump(_ p: Place) { settle(); guard p != at else { return }; to = nil; at = p; arrive(p, 0); moved() }
    private func run(_ a: Double, _ v: Double) { aim = a; speed = v; last = 0
        #if os(iOS)
        let l = CADisplayLink(target: self, selector: #selector(tick)); l.add(to: .main, forMode: .common); link = l
        #else
        settle()
        #endif
    }
    /// 不过头的弹簧：手指多快松开就多快接着走，越近越慢
    @objc private func tick(_ l: CADisplayLink) { let dt = last == 0 ? 1.0 / 60 : min(0.05, l.targetTimestamp - last); last = l.targetTimestamp; guard let aim else { return }; let w = 15.0
        for _ in 0..<4 { let h = dt / 4; if to == nil { pull += -pull * (1 - exp(-w * h)) } else { speed += (w * w * (aim - part) - 2 * w * speed) * h; part += speed * h } }; part = min(1, max(0, part))
        if to == nil ? abs(pull) < 0.002 : abs(aim - part) < 0.002 && abs(speed) < 0.1 { settle() } else { moved() } }
    /// 没停稳时又来一下：马上到位
    func settle() { guard let a = aim else { return }; link?.invalidate(); link = nil; aim = nil; pull = 0; if a == 1, let p = to { to = nil; part = 0; at = p; arrive(p, side) } else { to = nil; part = 0 }; moved() }
}

/// 两间中间的门框
final class Jamb: CAGradientLayer {
    static let wide = 22.0
    override init() { super.init(); func c(_ v: [Double]) -> CGColor { CGColor(red: v[0] / 255, green: v[1] / 255, blue: v[2] / 255, alpha: 1) }
        colors = [c([138, 108, 84]), c([201, 171, 143]), c([222, 197, 170]), c([201, 171, 143]), c([138, 108, 84])]; locations = [0, 0.14, 0.5, 0.86, 1]; startPoint = CGPoint(x: 0, y: 0.5); endPoint = CGPoint(x: 1, y: 0.5); isHidden = true; shadowColor = CGColor(gray: 0, alpha: 1); shadowOpacity = 0.28; shadowRadius = 12; shadowOffset = .zero }
    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { fatalError() }
}
