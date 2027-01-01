// 用 Metal 把网格画出来。先画表面并在模板里记下部件号；墨线 = 沿屏幕外法线撑大一圈后只画背面，不落在同一部件上，
// 所以部件内的接缝没有线，部件之间的遮挡有线。对应 proxy.js 的 Painter
import CoreGraphics
import Foundation
import Metal
import QuartzCore

private let SHADER = """
#include <metal_stdlib>
using namespace metal;
struct U { float4 view; float ink; float push; };
struct Out { float4 at [[position]]; float2 k; float3 q; };
vertex Out cat_v(uint i [[vertex_id]], const device float *b [[buffer(0)]], constant U &u [[buffer(1)]]) {
  const device float *v = b + i * 12; float2 s = float2(v[0], v[1]) + float2(v[3], v[4]) * u.ink * v[8]; float z = v[2] + (u.ink > 0. ? v[7] + u.push : 0.);
  Out o; o.k = float2(v[5], v[6]); o.q = float3(v[9], v[10], v[11]); o.at = float4((s.x - u.view.x) / u.view.z * 2. - 1., 1. - (s.y - u.view.y) / u.view.w * 2., .5 - z / 3000., 1.); return o; }
constant float3 INK = float3(35., 31., 32.) / 255.;
fragment float4 cat_ink() { return float4(INK, 1.); }
fragment float4 cat_f(Out o [[stage_in]], texture2d<float> art [[texture(0)]]) {
  constexpr sampler s(filter::linear, mip_filter::linear, address::clamp_to_edge);
  float w = max(fwidth(o.k.x), 1e-4); float3 face = art.sample(s, o.q.xy).rgb; if (o.q.z > .5) return float4(face, 1.);
  float3 M = mix(float3(255., 249., 239.), float3(239., 220., 202.), o.k.y) / 255.; return float4(mix(M, INK, clamp(o.k.x / w + .5, 0., 1.)), 1.); }
"""
private struct Uniform { var view: SIMD4<Float>, ink: Float, push: Float, pad = SIMD2<Float>(0, 0) }
/// 三帧轮着用的内存：GPU 还在读的那一份不去改
private final class Slot { let mesh: MTLBuffer; var face: MTLBuffer?, sheet: FaceSheet?; init(_ m: MTLBuffer) { mesh = m } }

/// 一只猫的画笔。每帧：build 再 draw。都在同一个线程上用
public final class CatPainter {
    public enum Part { /** 整只 */ case all
        /** 只画这几条腿，被身体挡住的地方不露出来（画在箱沿、窝沿前面用）*/ case legs([Foot])
        /** 只画这条前腿，不管谁挡着它（抱着东西时近侧那只前爪）*/ case arm(Foot) }
    public let mesh = CatMesh()
    private let face: Int, feat: (x: Int, y: Int, w: Int, h: Int)
    let device: MTLDevice, format: MTLPixelFormat, samples: Int
    private let surface: MTLRenderPipelineState, line: MTLRenderPipelineState, blank: MTLRenderPipelineState, art: MTLTexture
    private let mark: MTLDepthStencilState, away: MTLDepthStencilState, off64: MTLDepthStencilState, on64: MTLDepthStencilState, plain: MTLDepthStencilState
    private var index: MTLBuffer?, free: [Slot] = [], lock = NSLock(), color: MTLTexture?, depth: MTLTexture?, drawn: [Double] = [], under: [Double] = [], lift = 0.0, slot: Slot?
    private weak var ready: MTLCommandBuffer?

    /// format：画到什么格式的贴图上。用不带 sRGB 换算的格式（.bgra8Unorm、.rgba8Unorm），颜色才和网页一样。face：脸的贴图边长，猫画得小就用小的
    public init(_ device: MTLDevice, format: MTLPixelFormat = .bgra8Unorm, samples: Int = 4, face: Int = 1024) throws {
        self.face = face; feat = FaceSheet.feat(face); self.device = device; self.format = format; self.samples = samples; let lib = try device.makeLibrary(source: SHADER, options: nil)
        func pipe(_ f: String, _ mask: MTLColorWriteMask = .all) throws -> MTLRenderPipelineState { let d = MTLRenderPipelineDescriptor(); d.vertexFunction = lib.makeFunction(name: "cat_v"); d.fragmentFunction = lib.makeFunction(name: f); d.rasterSampleCount = samples; d.colorAttachments[0].pixelFormat = format; d.colorAttachments[0].writeMask = mask; d.depthAttachmentPixelFormat = .depth32Float_stencil8; d.stencilAttachmentPixelFormat = .depth32Float_stencil8; return try device.makeRenderPipelineState(descriptor: d) }
        surface = try pipe("cat_f"); line = try pipe("cat_ink"); blank = try pipe("cat_ink", [])
        func test(_ c: MTLCompareFunction?, _ mask: UInt32 = 255, _ pass: MTLStencilOperation = .keep) -> MTLDepthStencilState { let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = .lessEqual; d.isDepthWriteEnabled = true; if let c { let s = MTLStencilDescriptor(); s.stencilCompareFunction = c; s.readMask = mask; s.depthStencilPassOperation = pass; d.frontFaceStencil = s; d.backFaceStencil = s }; return device.makeDepthStencilState(descriptor: d)! }
        mark = test(.always, 255, .replace); away = test(.notEqual); off64 = test(.notEqual, 64); on64 = test(.equal, 64); plain = test(nil)
        let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: face, height: face, mipmapped: true); t.storageMode = .private; t.usage = .shaderRead; art = device.makeTexture(descriptor: t)! }

    /// 骨架变成顶点
    public func build(_ p: Pose, _ plan: Plan) { build(p) { plan.trail(p, $0) } }
    func build(_ p: Pose, trail: (Double) -> Double) { mesh.build(p, trail: trail); lift = p.v.fl; slot = nil }

    /// 画到 target 上，原来的内容清掉，没有猫的地方透明（颜色已乘透明度）。view 是 target 对应的那块世界（y 向下）。
    /// 猫站得多高（fl）已经算进去了，不用另外抬画布
    public func draw(_ target: MTLTexture, view: CGRect, in cmd: MTLCommandBuffer, _ part: Part = .all) {
        if color?.width != target.width || color?.height != target.height { func make(_ f: MTLPixelFormat, _ type: MTLTextureType) -> MTLTexture? { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: target.width, height: target.height, mipmapped: false); d.textureType = type; d.sampleCount = samples; d.usage = .renderTarget; d.storageMode = device.supportsFamily(.apple1) ? .memoryless : .private; return device.makeTexture(descriptor: d) }
            let type = samples > 1 ? MTLTextureType.type2DMultisample : .type2D; color = make(format, type); depth = make(.depth32Float_stencil8, type) } // 只在 GPU 片上用，不占内存
        let d = MTLRenderPassDescriptor(), c = d.colorAttachments[0]!; c.loadAction = .clear; c.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0); if samples > 1 { c.texture = color; c.resolveTexture = target; c.storeAction = .multisampleResolve } else { c.texture = target; c.storeAction = .store }
        d.depthAttachment.texture = depth; d.depthAttachment.loadAction = .clear; d.depthAttachment.clearDepth = 1; d.depthAttachment.storeAction = .dontCare; d.stencilAttachment.texture = depth; d.stencilAttachment.loadAction = .clear; d.stencilAttachment.storeAction = .dontCare
        prepare(cmd); guard let e = cmd.makeRenderCommandEncoder(descriptor: d) else { return }; encode(e, view: view, part); e.endEncoding() }

    /// 直接画到一层透明的 CAMetalLayer 上（格式同 init 的 format，framebufferOnly 可以开着）。没有可用的画面时返回 false
    @discardableResult public func draw(_ layer: CAMetalLayer, view: CGRect, _ part: Part = .all) -> Bool {
        guard let d = layer.nextDrawable(), let c = queue?.makeCommandBuffer() else { return false }; draw(d.texture, view: view, in: c, part); c.present(d); c.commit(); return true }
    private lazy var queue = device.makeCommandQueue()

    /// 开画之前：顶点放进 GPU 能读的内存；神情变了才重画脸
    public func prepare(_ cmd: MTLCommandBuffer) {
        if slot != nil && ready === cmd { return }; ready = cmd // 同一帧画两遍（先画腿再画整只），只准备一次
        if index == nil { index = mesh.T.withUnsafeBytes { device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) } }
        lock.lock(); let s = free.popLast() ?? Slot(device.makeBuffer(length: CatMesh.cap * CatMesh.floats * 4, options: .storageModeShared)!); lock.unlock(); slot = s
        s.mesh.contents().copyMemory(from: mesh.V, byteCount: mesh.n * CatMesh.floats * 4); paint(s, cmd); cmd.addCompletedHandler { [weak self] _ in guard let self else { return }; self.lock.lock(); self.free.append(s); self.lock.unlock() } }

    /// 画进调用方自己开的一遍里：颜色格式、采样数同 init，深度模板 depth32Float_stencil8，深度清成 1、模板清成 0。先调用 prepare
    public func encode(_ e: MTLRenderCommandEncoder, view: CGRect, _ part: Part = .all) {
        guard let s = slot, let index else { return }; let m = mesh; var u = Uniform(view: SIMD4(Float(view.minX), Float(view.minY + lift), Float(view.width), Float(view.height)), ink: 0, push: 0)
        func set(_ ink: Double, _ push: Float = 0) { u.ink = Float(ink); u.push = push; e.setVertexBytes(&u, length: MemoryLayout<Uniform>.stride, index: 1) }
        func tri(_ a: Int, _ b: Int) { e.drawIndexedPrimitives(type: .triangle, indexCount: b - a, indexType: .uint16, indexBuffer: index, indexBufferOffset: a * 2) }
        var legs: [Range<Int>]?; switch part { case .all: break; case .legs(let f): legs = f.map { m.legs[$0.rawValue] }; case .arm(let f): legs = [m.legs[f.rawValue]] }
        func each(_ ink: Bool, _ f: (UInt32) -> Void) { for i in 0..<m.H.count { if m.H[i] == 0 || (ink && !m.I[i]) { continue }; if let legs, !legs.contains(where: { $0.contains(i) }) { continue }
            f(UInt32(i == m.arms.0 || i == m.arms.1 ? 65 + i : i == m.torso || i == m.neck ? 64 : i + 1)); tri(m.O[i], m.O[i + 1]) } } // 整块藏着的不画
        e.setVertexBuffer(s.mesh, offset: 0, index: 0); e.setFragmentTexture(art, index: 0); e.setFrontFacing(.counterClockwise); e.setCullMode(.front) // 坐标系（右、朝观众、上）是左手系，所以朝外的面在屏幕上是顺时针
        set(0); if case .legs = part { e.setRenderPipelineState(blank); e.setDepthStencilState(plain); tri(0, m.T.count) } // 只画几条腿时，先按整只猫算好遮挡
        e.setRenderPipelineState(surface); e.setDepthStencilState(mark); each(false) { e.setStencilReferenceValue($0) }
        set(Shape.ink); e.setRenderPipelineState(line); e.setCullMode(.back); each(true) { e.setDepthStencilState($0 == 64 ? off64 : away); e.setStencilReferenceValue($0) }; if legs != nil { return }
        set(Shape.ink, -75); e.setDepthStencilState(on64); e.setStencilReferenceValue(64); tri(m.O[m.torso], m.O[m.torso + 1]) } // 胸腹的墨线落在前腿上：两个面贴得很近时不画，隔开了才画，免得胸口出现一截一截的断线

    private func paint(_ s: Slot, _ cmd: MTLCommandBuffer) {
        let a = mesh.head.art; if a.c == drawn { return }; let base = Array(a.c[..<a.eyes]), n = face, row = n * 4, whole = base != under, f = feat
        if s.face == nil { s.face = device.makeBuffer(length: row * n, options: .storageModeShared); s.sheet = FaceSheet(s.face!.contents(), n) }; let mem = s.face!.contents()
        if whole { s.sheet!.base(a); keep(mem) } else { restore(mem) }; s.sheet!.features(a); drawn = a.c; under = base
        guard let b = cmd.makeBlitCommandEncoder() else { return }; let (x, y, w, h) = whole ? (0, 0, n, n) : f
        b.copy(from: s.face!, sourceOffset: y * row + x * 4, sourceBytesPerRow: row, sourceBytesPerImage: row * h, sourceSize: MTLSize(width: w, height: h, depth: 1), to: art, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin(x: x, y: y, z: 0)); b.generateMipmaps(for: art); b.endEncoding() }
    /// 没有五官的底子留一份，下回只把五官那一块铺回去
    private lazy var clean = UnsafeMutableRawPointer.allocate(byteCount: feat.w * feat.h * 4, alignment: 64)
    private func rows(_ f: (Int, Int) -> Void) { let q = feat; for y in 0..<q.h { f(((y + q.y) * face + q.x) * 4, y * q.w * 4) } }
    private func keep(_ m: UnsafeMutableRawPointer) { let w = feat.w * 4, c = clean; rows { (c + $1).copyMemory(from: m + $0, byteCount: w) } }
    private func restore(_ m: UnsafeMutableRawPointer) { let w = feat.w * 4, c = clean; rows { (m + $0).copyMemory(from: c + $1, byteCount: w) } }
    deinit { clean.deallocate() }
}
