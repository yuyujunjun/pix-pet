// 画面：屋子、影子、猫在同一遍里画完，一起上屏。每一片画存成显卡里的一张图，内容没变就不重画，镜头走动只是挪它。
// 只在画面那条线程上用。大图要重画时在后台画，画好再换，这之前先用旧的
import Metal
import PixArt
import PixBody
import PixCore
import QuartzCore

private let SHADER = """
#include <metal_stdlib>
using namespace metal;
struct U { float4 view, box; float4 oval; float alpha; };
struct Out { float4 at [[position]]; float2 uv, p; };
vertex Out quad_v(uint i [[vertex_id]], constant U &u [[buffer(0)]]) {
  float2 c = float2(i & 1, i >> 1), p = u.box.xy + c * u.box.zw; Out o; o.uv = c; o.p = p; o.at = float4((p.x - u.view.x) / u.view.z * 2. - 1., 1. - (p.y - u.view.y) / u.view.w * 2., 0., 1.); return o; }
fragment float4 quad_f(Out o [[stage_in]], constant U &u [[buffer(0)]], texture2d<float> art [[texture(0)]]) { constexpr sampler s(filter::linear, address::clamp_to_edge); return art.sample(s, o.uv) * u.alpha; }
fragment float4 oval_f(Out o [[stage_in]], constant U &u [[buffer(0)]]) { float d = length((o.p - u.oval.xy) / u.oval.zw); float a = clamp((1. - d) / max(fwidth(d), 1e-5) + .5, 0., 1.) * u.alpha; return float4(float3(35., 31., 32.) / 255. * a, a); }
"""
private struct Uniform { var view: SIMD4<Float>, box: SIMD4<Float>, oval = SIMD4<Float>(0, 0, 1, 1), alpha: Float, pad = SIMD3<Float>(0, 0, 0) }
private func four(_ r: CGRect) -> SIMD4<Float> { SIMD4(Float(r.minX), Float(r.minY), Float(r.width), Float(r.height)) }

final class Canvas: @unchecked Sendable {
    let device: MTLDevice; private let queue: MTLCommandQueue, cat: CatPainter, picture: MTLRenderPipelineState, oval: MTLRenderPipelineState, flat: MTLDepthStencilState
    private struct Sheet { var tex: MTLTexture?, key: String?, px = 0.0, box = CGRect.zero, busy = false }
    private var sheets: [String: Sheet] = [:], color: MTLTexture?, depth: MTLTexture?
    private let shop = DispatchQueue(label: "pix.art", qos: .userInitiated), lock = NSLock(); private var fresh: [(id: String, sheet: Sheet)] = []
    /// face：脸的贴图边长
    init(face: Int = 1024) {
        device = MTLCreateSystemDefaultDevice()!; queue = device.makeCommandQueue()!; cat = try! CatPainter(device, face: face); let lib = try! device.makeLibrary(source: SHADER, options: nil), dev = device
        func pipe(_ f: String) -> MTLRenderPipelineState { let d = MTLRenderPipelineDescriptor(), c = d.colorAttachments[0]!; d.vertexFunction = lib.makeFunction(name: "quad_v"); d.fragmentFunction = lib.makeFunction(name: f); d.rasterSampleCount = 4; d.depthAttachmentPixelFormat = .depth32Float_stencil8; d.stencilAttachmentPixelFormat = .depth32Float_stencil8
            c.pixelFormat = .bgra8Unorm; c.isBlendingEnabled = true; c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha; return try! dev.makeRenderPipelineState(descriptor: d) }
        picture = pipe("quad_f"); oval = pipe("oval_f"); let s = MTLDepthStencilDescriptor(); s.depthCompareFunction = .always; s.isDepthWriteEnabled = false; flat = device.makeDepthStencilState(descriptor: s)! }

    /// 一帧里处理器要做的：图备齐，猫的网格搭好。之后 draw 只用这里存下的，不再看屋子
    private var ready: (back: [(MTLTexture, CGRect, Double)], front: [(MTLTexture, CGRect, Double)], shadow: [Shadow], view: CGRect)?
    func prepare(_ all: [Piece], _ c: Camera, _ plan: Plan, _ p: Pose, scale: Double) {
        lock.lock(); let done = fresh; fresh = []; lock.unlock(); for d in done where sheets[d.id] != nil { sheets[d.id] = d.sheet }
        let px = c.k * scale, sky = min(-1400, c.top), catZ = p.v[.z].rounded(), catH = p.v[.fl] + 1; var seen = Set<String>(), back: [(MTLTexture, CGRect, Double)] = [], front = back
        for q in all { seen.insert(q.id); var s = sheets[q.id] ?? Sheet()
            if !s.busy, s.px != px || q.key == nil || s.key != q.key {
                let a = q.art(), b = a.box.intersection(CGRect(x: -100 - q.at.x, y: sky - q.at.y, width: max(World.end, c.left + c.w) + 120, height: 1400 - sky)).integral, id = q.id, key = q.key
                if !calm, s.tex != nil, b.width * b.height * px * px > 300_000 { s.busy = true; let work = Job { [self] in let n = Sheet(tex: raster(a, b, px), key: key, px: px, box: b); lock.lock(); fresh.append((id, n)); lock.unlock() }; shop.async { work.run() } }
                else { s = Sheet(tex: b.isEmpty ? nil : raster(a, b, px), key: key, px: px, box: b) } }
            sheets[q.id] = s; guard let t = s.tex, q.alpha > 0 else { continue }; let it = (t, s.box.offsetBy(dx: q.at.x, dy: q.at.y), q.alpha)
            if q.z.rounded() < catZ || q.z.rounded() == catZ && q.h < catH { back.append(it) } else { front.append(it) } }
        for id in sheets.keys where !seen.contains(id) { sheets[id] = nil }
        cat.build(p, plan); ready = (back, front, plan.layers(p).shadow, CGRect(x: c.left, y: c.top, width: c.w, height: c.h)) }
    func draw(_ to: CAMetalDrawable) { guard let cmd = queue.makeCommandBuffer() else { return }; paint(to.texture, cmd); cmd.present(to); cmd.commit() }
    private func paint(_ t: MTLTexture, _ cmd: MTLCommandBuffer) {
        guard let r = ready else { return }; let dev = device
        if color?.width != t.width || color?.height != t.height { func make(_ f: MTLPixelFormat) -> MTLTexture? { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: t.width, height: t.height, mipmapped: false); d.textureType = .type2DMultisample; d.sampleCount = 4; d.usage = .renderTarget; d.storageMode = .memoryless; return dev.makeTexture(descriptor: d) }; color = make(.bgra8Unorm); depth = make(.depth32Float_stencil8) }
        let d = MTLRenderPassDescriptor(), c = d.colorAttachments[0]!; c.texture = color; c.resolveTexture = t; c.loadAction = .clear; c.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: clear ? 0 : 1); c.storeAction = .multisampleResolve
        d.depthAttachment.texture = depth; d.depthAttachment.loadAction = .clear; d.depthAttachment.clearDepth = 1; d.depthAttachment.storeAction = .dontCare; d.stencilAttachment.texture = depth; d.stencilAttachment.loadAction = .clear; d.stencilAttachment.storeAction = .dontCare
        cat.prepare(cmd); guard let e = cmd.makeRenderCommandEncoder(descriptor: d) else { return }; let view = four(r.view)
        func quad(_ u: Uniform) { var u = u; e.setVertexBytes(&u, length: MemoryLayout<Uniform>.stride, index: 0); e.setFragmentBytes(&u, length: MemoryLayout<Uniform>.stride, index: 0); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4) }
        func pictures(_ all: [(MTLTexture, CGRect, Double)]) { e.setRenderPipelineState(picture); e.setDepthStencilState(flat); e.setCullMode(.none); for (t, b, a) in all where b.intersects(r.view) { e.setFragmentTexture(t, index: 0); quad(Uniform(view: view, box: four(b), alpha: Float(a))) } }
        let him = r.view.offsetBy(dx: -slip, dy: 0); pictures(r.back); e.setRenderPipelineState(oval)
        for s in r.shadow { var b = CGRect(x: s.x - s.rx - 4, y: s.y - s.ry - 4, width: 2 * s.rx + 8, height: 2 * s.ry + 8); if let k = s.clip { b = b.intersection(k) }; if !b.isEmpty, !bare { quad(Uniform(view: four(him), box: four(b), oval: SIMD4(Float(s.x), Float(s.y), Float(s.rx), Float(s.ry)), alpha: Float(s.alpha))) } }
        if !bare { cat.encode(e, view: him) }; pictures(r.front); e.endEncoding() }
    /// 拍一张，录片子用。bare：没有猫。大图也当场画好
    var clear = false, bare = false, calm = false, slip = 0.0
    func photo(_ all: [Piece], _ c: CGRect, _ plan: Plan, _ p: Pose, px: Double) -> CGImage {
        calm = true; var cam = Camera(); cam.aim(c, px); prepare(all, cam, plan, p, scale: 1); let w = Int(c.width * px), h = Int(c.height * px)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared; let t = device.makeTexture(descriptor: d)!, cmd = queue.makeCommandBuffer()!
        paint(t, cmd); cmd.commit(); cmd.waitUntilCompleted(); let g = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: (clear ? CGImageAlphaInfo.premultipliedFirst : .noneSkipFirst).rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        t.getBytes(g.data!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0); return g.makeImage()! }

    private func raster(_ a: Art, _ b: CGRect, _ px: Double) -> MTLTexture? {
        guard let c = Self.paper(a, b, px), let m = c.data else { return nil }; let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: c.width, height: c.height, mipmapped: false); d.usage = .shaderRead
        let t = device.makeTexture(descriptor: d); t?.replace(region: MTLRegionMake2D(0, 0, c.width, c.height), mipmapLevel: 0, withBytes: m, bytesPerRow: c.bytesPerRow); return t }
    /// 隔壁那间的样子，没有猫，滑动时用
    static func still(_ all: [Piece], _ c: Camera, _ size: CGSize, _ scale: Double) -> CGImage? {
        guard let g = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        let k = c.k * scale; g.translateBy(x: 0, y: size.height * scale); g.scaleBy(x: k, y: -k); g.translateBy(x: -c.left, y: -c.top); for q in all { q.placed.draw(in: g) }; return g.makeImage() }
    private static func paper(_ a: Art, _ b: CGRect, _ px: Double) -> CGContext? {
        guard let c = CGContext(data: nil, width: max(1, Int(ceil(b.width * px))), height: max(1, Int(ceil(b.height * px))), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        c.translateBy(x: 0, y: Double(c.height)); c.scaleBy(x: Double(c.width) / b.width, y: -Double(c.height) / b.height); c.translateBy(x: -b.minX, y: -b.minY); a.draw(in: c); return c }
    static func image(_ a: Art, _ b: CGRect, _ px: Double) -> CGImage? { paper(a, b, px)?.makeImage() }
}
/// 交给后台的一件活，交出去以后这边不再碰
private struct Job: @unchecked Sendable { let run: () -> Void }
