// 网格：顶点直接写进定长数组，每帧复用；连接关系只在第一帧建立一次，之后永远不变。对应 proxy.js 的 Mesh
// 睡姿：每个顶点除了立体位置，还算出它在认可的睡姿里的位置，按权重连续挪过去。没有第二套画，也没有切换点
import Foundation

/// 一圈截面：c 中心，U 侧向，a、b 半径，k 黑白，h 背上加高，d 推前，w 墨线粗细，z 深度。su、sg 只有躯干用：这一圈在脊柱上哪里、胖了几成。hu 只有有花纹的腿用：在腿上几成
struct Ring { var c: P3, U: P3, a: Double, b: Double, k = -99.0, h = 0.0, d: Double? = nil, w = 1.0, z = 0.0, su = 0.0, sg = 0.0, hu: Double? = nil }
/// 一个部件的睡姿目标
struct RestPart { enum Kind { case body, tail, neck, leg }
    var kind: Kind, A: Curve, B: Curve, m: Double, off: Double, oy: Double, full: Bool, d: Double, th: Double, g: Double, w = 1.0, leg = 0, paw = SIMD4<Double>(repeating: 0), soft = 0.0, bare = 0.0, shin = 0.0, fold = 0.0, pelt = false }

/// 圆周和半圆的余弦、正弦表
struct Circle { let c: [Double], s: [Double]
    static let c12 = Circle(12), c14 = Circle(14), c28 = Circle(28), c40 = Circle(40), c72 = Circle(72), a4 = Circle(arc: 4), a15 = Circle(arc: 15)
    static func of(_ n: Int) -> Circle { switch n { case 12: return c12; case 14: return c14; case 28: return c28; case 40: return c40; case 72: return c72; default: fatalError("没有这种圈") } }
    init(_ n: Int) { c = (0..<n).map { cos(2 * PI * Double($0) / Double(n)) }; s = (0..<n).map { sin(2 * PI * Double($0) / Double(n)) } }
    init(arc n: Int) { c = (0...n).map { cos(PI * Double($0) / Double(n)) }; s = (0...n).map { max(1e-3, sin(PI * Double($0) / Double(n))) } } }
@inline(__always) func cross(_ a: P3, _ b: P3) -> P3 { P3(a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]) }
@inline(__always) func unit(_ a: P3) -> P3 { let l = len(a); return a / (l == 0 ? 1 : l) }

/// 一帧的顶点。每个顶点 12 个 Float：[x, y, 深度, 外法线 x, y, 黑白 k, 暗部, 墨线推后, 墨线粗细, 贴图 u, v, 用不用贴图]
public final class CatMesh {
    public static let floats = 12
    static let cap = 28000
    struct Run { var n0: Int, n1: Int, seg: Int, flip: Bool, part: Int, show: UInt8 }
    public let V: UnsafeMutablePointer<Float>
    let P: UnsafeMutablePointer<Float>, N: UnsafeMutablePointer<Float>, Z: UnsafeMutablePointer<Float>, KC: UnsafeMutablePointer<Double>, mid: UnsafeMutablePointer<Ring>
    /// 顶点数、三角形下标、每个部件从第几个下标起、要不要描边、眼下露不露面（0 整块藏着）
    @exclusivity(unchecked) public private(set) var n = 0, T: [UInt16] = [], O: [Int] = [], I: [Bool] = [], H: [UInt8] = []
    /// 躯干、颈的部件号；每条腿占哪些部件；趴着时哪一侧是近的
    var torso = 0, neck = 0, legs = [Range<Int>](repeating: 0..<0, count: 4), nearLeft: Bool?
    @exclusivity(unchecked) var runs: [Run] = [], building = true, idx = -1, run = 0, R: RestPart?, z = 0.0, rest: Rest?
    /// 趴着时近侧的那只前爪；站着、坐着是 nil。抱着东西时要把它单独画到东西前面
    public var nearPaw: Foot? { nearLeft.map { $0 ? .LF : .RF } }
    var arms: (Int, Int) { (legs[0].lowerBound, legs[1].lowerBound) }
    let head = CatHead()
    public init() {
        func make<X>(_ n: Int, _ x: X) -> UnsafeMutablePointer<X> { let p = UnsafeMutablePointer<X>.allocate(capacity: n); p.initialize(repeating: x, count: n); return p }
        V = make(CatMesh.cap * 12, 0); P = make(CatMesh.cap * 3, 0); N = make(CatMesh.cap * 2 + 1600, 0); Z = make(CatMesh.cap, 0); KC = make(128, 0); mid = make(64, Ring(c: P3(), U: P3(), a: 0, b: 0)) }
    deinit { V.deallocate(); P.deallocate(); N.deallocate(); Z.deallocate(); KC.deallocate(); mid.deallocate() }

    func reset() { n = 0; building = T.isEmpty; if building { O = []; I = []; H = []; runs = [] }; idx = -1; run = 0; R = nil; z = 0 }
    /// 从这里开始是一个新部件；部件自己的墨线不画在自己身上
    @discardableResult func part(plain: Bool = false) -> Int { idx += 1; if building { O.append(T.count); I.append(!plain); H.append(1) }; return idx }
    @inline(__always) func put(_ x: Double, _ zz: Double, _ h: Double, _ k: Double, _ shade: Double, _ push: Double, _ w: Double, _ u: Double, _ v: Double, _ tex: Float) {
        let p = P + n * 3, o = V + n * 12; Z[n] = Float(z); p[0] = Float(x); p[1] = Float(zz); p[2] = Float(h); o[5] = Float(k); o[6] = Float(shade); o[7] = Float(push); o[8] = Float(w); o[9] = Float(u); o[10] = Float(v); o[11] = tex; n += 1 }
    /// 一块曲面放完了。ink：这块要不要描边，不描的不用算法线
    func quads(_ n0: Int, _ rows: Int, _ seg: Int, _ ink: Bool = true) {
        if !building { runs[run].show = ink && I[idx] ? 2 : 1; run += 1; return }
        let i0 = T.count; for i in 0..<(rows - 1) { for j in 0..<seg { let a = n0 + i * seg + j, b = n0 + i * seg + (j + 1) % seg; for q in [a, b, a + seg, b, b + seg, a + seg] { T.append(UInt16(q)) } } }
        func at(_ q: UInt16) -> P3 { let p = P + Int(q) * 3; return P3(Double(p[0]), Double(p[1]), Double(p[2])) }
        let o = at(T[i0]); var v = 0.0; for i in stride(from: i0, to: T.count, by: 3) { v += ((at(T[i]) - o) * cross(at(T[i + 1]) - o, at(T[i + 2]) - o)).sum() }
        if v < 0 { for i in stride(from: i0, to: T.count, by: 3) { T.swapAt(i, i + 1) } } // 体积为负就翻转，保证法线朝外
        runs.append(Run(n0: n0, n1: n, seg: seg, flip: v < 0, part: idx, show: 2)) }
    /// 这块眼下看不见：缩成一点，占着位置。上一帧就藏着的，什么都不用做。第一次建连接关系时照常放，返回 false
    func gone() -> Bool { if building { return false }; let r = runs[run]; n = r.n1; if r.show != 0 { runs[run].show = 0; (P + r.n0 * 3).update(repeating: 0, count: (r.n1 - r.n0) * 3); (V + r.n0 * 12).update(repeating: 0, count: (r.n1 - r.n0) * 12) }; run += 1; return true }

    /// 沿曲线的管子，两端半球。k：花纹随位置变（只有躯干）
    @inline(__always) func limb(_ m: Int, cap: Int = 9, seg: Int = 40, shade: Double = 0, push: Double = 0, cap0: Double? = nil, cap1: Double? = nil, coat: Bool = false, _ at: (Double) -> Ring) {
        let n0 = n, L = m + 2 * cap, lie = R != nil && !building; var ink = R != nil
        if lie && R!.full { n += L * seg; (Z + n0).update(repeating: 0, count: n - n0) } else {
            for i in 0..<m { mid[i] = at(Double(i) / Double(m - 1)) }; let r0 = cap0 ?? mid[0].b, r1 = cap1 ?? mid[m - 1].b, tb = Circle.of(seg)
            for q in 0..<m { let T = unit(mid[min(m - 1, q + 1)].c - mid[max(0, q - 1)].c), W = unit(cross(T, mid[q].U)), U = cross(W, T)
                func one(_ off: Double, _ sc: Double) { ring(mid[q], T, U, W, off, sc, tb, shade, push, coat); if mid[q].w != 0 { ink = true } }
                if q == 0 { for i in 0..<cap { let a = PI / 2 * Double(i) / Double(cap); one(-r0 * cos(a), max(1e-3, sin(a))) } }
                one(0, 1)
                if q == m - 1 { for i in stride(from: cap - 1, through: 0, by: -1) { let a = PI / 2 * Double(i) / Double(cap); one(r1 * cos(a), max(1e-3, sin(a))) } } } }
        if lie { over(n0, L, seg) }; quads(n0, L, seg, ink) }
    /// 一圈站姿的截面
    private func ring(_ q: Ring, _ T: P3, _ U: P3, _ W: P3, _ off: Double, _ sc: Double, _ tb: Circle, _ shade: Double, _ push: Double, _ coat: Bool) {
        let c = q.c + T * off, ra = q.a * sc, rb = q.b * sc, h = q.h, z = Float(q.z), k = Float(q.k), sh = Float(shade), dp = Float(q.d ?? push), w = Float(q.w), seg = tb.c.count, uo = q.su + off
        tb.c.withUnsafeBufferPointer { CS in tb.s.withUnsafeBufferPointer { SN in
            var p = P + n * 3, o = V + n * 12
            for j in 0..<seg { let sn = SN[j], x = ra * CS[j], y = rb * sn, y1 = sn > 0 ? y + h * sn * sn * sn : y, r = c + U * x + W * y1
                Z[n + j] = z; p[0] = Float(r[0]); p[1] = Float(r[1]); p[2] = Float(r[2]); p += 3
                o[5] = coat ? Float(Coat.body(CS[j] > 0, uo, -y / q.sg + 30)) : q.hu.map { Float(Coat.leg($0, sn)) } ?? k
                o[6] = sh; o[7] = dp; o[8] = w; o[9] = 0; o[10] = 0; o[11] = 0; o += 12 } } }
        n += seg }
    /// 把这些圈按权重移向睡姿里两条边之间的那一点。full：已经全躺下，站姿那遍不用算
    private func over(_ n0: Int, _ L: Int, _ seg: Int) {
        let R = self.R!, rest = self.rest!, coat = R.kind == .body, fold = R.soft == 0 ? R.fold : 0, tb = Circle.of(seg), half = seg * 3 / 2, inv = 1 / (1 + K * K)
        R.A.withUnsafeBufferPointer { RA in R.B.withUnsafeBufferPointer { RB in tb.c.withUnsafeBufferPointer { CS in tb.s.withUnsafeBufferPointer { SN in
            for i in 0..<L { let a = RA[i], b = RB[i] - a, v = Double(i) / Double(L), wv = sin(PI * (Double(i) + 0.5) / Double(L)), deep = R.d + rest.deep(R, v), thin = fold != 0 ? 1 - ease((v - 0.5) / 0.22) : 0
                let wr = R.soft != 0 ? R.w * lerp(1, ease((v - R.bare) / 0.22), R.soft) : R.w * (1 - R.shin * ease((v - 0.4) / 0.12) * ease((0.86 - v) / 0.08)), n1 = n0 + i * seg; var p = P + n1 * 3, o = V + n1 * 12
                for j in 0..<seg { let sn = SN[j], t = (1 + sn) / 2, X = a[0] + b[0] * t, Y = a[1] + b[1] * t, g = R.full ? 1 : coat ? rest.gBody(X) : R.g; if !(g > 0) { p += 3; o += 12; continue }
                    let sx = R.m * (X + R.off), sy = Y + R.oy, D = deep + R.m * CS[j] * R.th * wv, Z = (D + K * (sy - G)) * inv, H = G + K * Z - sy, w = fold != 0 ? R.w * (1 - fold * t * thin) : wr
                    if coat { let mj = (half - j) % seg /* 前后对称的两点花纹一样，只算一次 */; KC[j] = mj < j ? KC[mj] : rest.coat(X, Y, g, i, sn) } else if R.pelt { KC[j] = Coat.leg(clamp((Double(i) - 9) / Double(L - 19)), sn) }
                    if g == 1 { p[0] = Float(sx); p[1] = Float(Z); p[2] = Float(H); o[6] = 0; o[7] = 0; o[8] = Float(w); if coat || R.pelt { o[5] = Float(KC[j]) } } else {
                        CatMesh.pull(p, sx, g); CatMesh.pull(p + 1, Z, g); CatMesh.pull(p + 2, H, g); if coat || R.pelt { CatMesh.pull(o + 5, KC[j], g) }; CatMesh.pull(o + 6, 0, g); CatMesh.pull(o + 7, 0, g); CatMesh.pull(o + 8, w, g) }
                    p += 3; o += 12 } } } } } } }
    @inline(__always) static func pull(_ p: UnsafeMutablePointer<Float>, _ to: Double, _ g: Double) { let a = Double(p[0]); p[0] = Float(a + (to - a) * g) }
    /// 椭球；floor：不穿过地面
    func ball(_ c: P3, _ F: P3, _ S: P3, _ U: P3, _ a: Double, _ b: Double, _ h: Double, _ floor: Double, _ shade: Double = 0, _ push: Double = 0) {
        let A = Circle.a15, tb = Circle.c40, n0 = n, Q = building ? nil : R, g = Q?.g ?? 0, e = Q?.paw ?? SIMD4(repeating: 0), deep = Q.map { $0.d + rest!.deep($0, 1) } ?? 0, inv = 1 / (1 + K * K)
        for i in 0...15 { let s = A.s[i]; for j in 0..<40 { let q = c + F * (a * A.c[i]) + S * (b * s * tb.c[j]) + U * (h * s * tb.s[j]); put(q[0], q[1], max(floor, q[2]), -99, shade, push, 1, 0, 0, 0)
            if g > 0 { let Q = Q!, p = P + (n - 1) * 3, o = V + (n - 1) * 12, X = Q.m * (e[0] - e[2] * A.c[i] + Q.off), Y = e[1] - e[3] * s * tb.s[j] + Q.oy, D = deep + Q.m * 8 * s * tb.c[j], Z = (D + K * (Y - G)) * inv, H = G + K * Z - Y // 移向睡姿里爪子上的那一点
                CatMesh.pull(p, X, g); CatMesh.pull(p + 1, Z, g); CatMesh.pull(p + 2, H, g); CatMesh.pull(o + 6, 0, g); CatMesh.pull(o + 7, 0, g); CatMesh.pull(o + 8, 1, g) } } }
        quads(n0, 16, 40) }
    /// 从第 n0 个点到现在画出来的这一团：中心和半宽半高
    func span(_ n0: Int) -> SIMD4<Double> { var a = 1e9, b = -1e9, c = 1e9, d = -1e9; for i in n0..<n { let p = P + i * 3, x = Double(p[0]), y = G + K * Double(p[1]) - Double(p[2]); a = min(a, x); b = max(b, x); c = min(c, y); d = max(d, y) }; return SIMD4((a + b) / 2, (c + d) / 2, (b - a) / 2, (d - c) / 2) }
    /// 肉垫：面向观众的一小片，画在屏幕 (x, y)、深度 d。ax、ay 是两条半轴，keep 把点收进爪子里
    @inline(__always) func dot(_ x: Double, _ y: Double, _ d: Double, _ ax: P2, _ ay: P2, _ keep: (Double, Double) -> P2) {
        if ax == P2(0, 0) && ay == P2(0, 0) && gone() { return }; let n0 = n, A = Circle.a4, tb = Circle.c14, uv = CatHead.PAD
        for i in 0...4 { for j in 0..<14 { let c = tb.c[j] * A.s[i], q = tb.s[j] * A.s[i], X = keep(x + ax[0] * c + ay[0] * q, y + ax[1] * c + ay[1] * q), D = d + 3 * A.c[i], Z = (D + K * (X[1] - G)) / (1 + K * K); put(X[0], Z, G + K * Z - X[1], 0, 0, 0, 1, uv[0], uv[1], 1) } }; quads(n0, 5, 14) }

    /// 法线由三角面累加，再换到屏幕：[x, y, 深度]，外法线屏幕分量 [nx, −nh]。纵深那一项画面上用不到，不算；藏着的、不描边的整块跳过
    func finish() {
        if building { O.append(T.count) }
        for i in H.indices { H[i] = 0 }
        for r in runs { if r.show == 0 { continue }; H[r.part] |= r.show; let n0 = r.n0, n1 = r.n1; if r.show > 1 {
            normals(r) }
            var p = P + n0 * 3, o = V + n0 * 12; for i in n0..<n1 { o[0] = p[0]; o[1] = Float(G + K * Double(p[1]) - Double(p[2])); o[2] = Float(Double(p[1]) + K * Double(p[2]) + Double(Z[i])); p += 3; o += 12 } } }
    /// 一格两个三角形 a b c、b d c。先按行摊开算每格的两个面法线，再加到四个角上；全用 Float，编译器能八个一起算
    private func normals(_ r: Run) {
        let seg = r.seg, w = 100 /* 最宽的一圈是耳朵，96 点 */, B = N, Nx = N + 16 * w, Nz = Nx + CatMesh.cap, P = self.P, V = self.V, n0 = r.n0, n1 = r.n1, g: Float = r.flip ? -1 : 1 // 反着绕的，法线反过来就是
        (Nx + n0).update(repeating: 0, count: n1 - n0); (Nz + n0).update(repeating: 0, count: n1 - n0)
        func row(_ k: Int, _ s: Int) { let x = B + k * w, y = x + w, z = y + w; var p = P + s * 3; for j in 0..<seg { x[j] = p[0]; y[j] = p[1]; z[j] = p[2]; p += 3 }; x[seg] = x[0]; y[seg] = y[0]; z[seg] = z[0] }
        let x1 = B + 6 * w, z1 = x1 + w, x2 = z1 + w, z2 = x2 + w; var s = n0, k = 0; row(0, s)
        while s + seg < n1 { let ax = B + k * w, ay = ax + w, az = ay + w, cx = B + (3 - k) * w, cy = cx + w, cz = cy + w; row(3 - k, s + seg)
            for j in 0..<seg { let bx = ax[j + 1], by = ay[j + 1], bz = az[j + 1], ex = cx[j], ey = cy[j], ez = cz[j], ux = bx - ax[j], uy = by - ay[j], uz = bz - az[j], vx = ex - ax[j], vy = ey - ay[j], vz = ez - az[j], sx = cx[j + 1] - bx, sy = cy[j + 1] - by, sz = cz[j + 1] - bz, tx = ex - bx, ty = ey - by, tz = ez - bz
                x1[j] = uy * vz - uz * vy; z1[j] = ux * vy - uy * vx; x2[j] = sy * tz - sz * ty; z2[j] = sx * ty - sy * tx }
            let a = Nx + s, b = Nz + s, c = a + seg, d = b + seg
            for j in 0..<seg { a[j] += x1[j]; b[j] += z1[j]; c[j] += x1[j] + x2[j]; d[j] += z1[j] + z2[j] }
            for j in 1..<seg { a[j] += x1[j - 1] + x2[j - 1]; b[j] += z1[j - 1] + z2[j - 1]; c[j] += x2[j - 1]; d[j] += z2[j - 1] }
            a[0] += x1[seg - 1] + x2[seg - 1]; b[0] += z1[seg - 1] + z2[seg - 1]; c[0] += x2[seg - 1]; d[0] += z2[seg - 1]; s += seg; k = 3 - k }
        for i in n0..<n1 { let o = V + i * 12, x = g * Nx[i], y = -g * Nz[i], l = (x * x + y * y).squareRoot(), q = l == 0 ? 1 : 1 / l; o[3] = x * q; o[4] = y * q } }
}
