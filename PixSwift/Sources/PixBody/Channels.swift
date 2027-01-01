// 由 tools 生成：每条轨道的名字和存取。改通道就改这里
import Foundation
/// 一条通道
public enum Ch: Int, CaseIterable { case x, z, yawC, yawP, yawH, hC, hP, fl, headF, headU, tilt, look, blink, w, h, tail, arch, wig, push, tailIn, gz, gx, snf, hy, wCx, wCz, wPx, wPz, dC, dP, ex, ey, nod, aYou, aX, aY, aH, aE, mTail, mLid, mEar, mHead, mStop, sneer, sad, whisk, smile, lap, pit, toss, fol, aim, sip, limp, ring, puff, rip, sit, cmp, tuck, rump, hdx, hdy, roll, happy, mad, squint, yawn, tongue, nose, flatA, flatB, lash, tailF, pad, pup, tip, flop, hug, kick, jig, n0, nx, ny, nr, nk, f0, fx, fy, fr, fk, k0, kx, ky, kr, kk, va, vs, vb, vh, vl, low, rise, loom, lay, turnC, turnP, wag, onF, ofF, onH, ofH, onB, ofB, toe, flopB, flopH, loaf, att, still, chin
    public static let tracks = 115 // 前面这些有轨道，后面几个是求姿势时算出来的
    static let byName = Dictionary(uniqueKeysWithValues: allCases.map { (String(describing: $0), $0) })
    init(_ s: String) { self = Ch.byName[s]! }
    
}
/// 某一刻每条通道的值
public struct V {
    var s = [Double](repeating: 0, count: Ch.allCases.count)
    /// 全部身体参数，录片子时比头尾用
    public var all: [Double] { s }
    public subscript(_ c: Ch) -> Double { get { s[c.rawValue] } set { s[c.rawValue] = newValue } }
    var x: Double { get { s[0] } set { s[0] = newValue } }
    var z: Double { get { s[1] } set { s[1] = newValue } }
    var yawC: Double { get { s[2] } set { s[2] = newValue } }
    var yawP: Double { get { s[3] } set { s[3] = newValue } }
    var yawH: Double { get { s[4] } set { s[4] = newValue } }
    var hC: Double { get { s[5] } set { s[5] = newValue } }
    var hP: Double { get { s[6] } set { s[6] = newValue } }
    var fl: Double { get { s[7] } set { s[7] = newValue } }
    var headF: Double { get { s[8] } set { s[8] = newValue } }
    var headU: Double { get { s[9] } set { s[9] = newValue } }
    var tilt: Double { get { s[10] } set { s[10] = newValue } }
    var look: Double { get { s[11] } set { s[11] = newValue } }
    var blink: Double { get { s[12] } set { s[12] = newValue } }
    var w: Double { get { s[13] } set { s[13] = newValue } }
    var h: Double { get { s[14] } set { s[14] = newValue } }
    var tail: Double { get { s[15] } set { s[15] = newValue } }
    var arch: Double { get { s[16] } set { s[16] = newValue } }
    var wig: Double { get { s[17] } set { s[17] = newValue } }
    var push: Double { get { s[18] } set { s[18] = newValue } }
    var tailIn: Double { get { s[19] } set { s[19] = newValue } }
    var gz: Double { get { s[20] } set { s[20] = newValue } }
    var gx: Double { get { s[21] } set { s[21] = newValue } }
    var snf: Double { get { s[22] } set { s[22] = newValue } }
    var hy: Double { get { s[23] } set { s[23] = newValue } }
    var wCx: Double { get { s[24] } set { s[24] = newValue } }
    var wCz: Double { get { s[25] } set { s[25] = newValue } }
    var wPx: Double { get { s[26] } set { s[26] = newValue } }
    var wPz: Double { get { s[27] } set { s[27] = newValue } }
    var dC: Double { get { s[28] } set { s[28] = newValue } }
    var dP: Double { get { s[29] } set { s[29] = newValue } }
    var ex: Double { get { s[30] } set { s[30] = newValue } }
    var ey: Double { get { s[31] } set { s[31] = newValue } }
    var nod: Double { get { s[32] } set { s[32] = newValue } }
    var aYou: Double { get { s[33] } set { s[33] = newValue } }
    var aX: Double { get { s[34] } set { s[34] = newValue } }
    var aY: Double { get { s[35] } set { s[35] = newValue } }
    var aH: Double { get { s[36] } set { s[36] = newValue } }
    var aE: Double { get { s[37] } set { s[37] = newValue } }
    var mTail: Double { get { s[38] } set { s[38] = newValue } }
    var mLid: Double { get { s[39] } set { s[39] = newValue } }
    var mEar: Double { get { s[40] } set { s[40] = newValue } }
    var mHead: Double { get { s[41] } set { s[41] = newValue } }
    var mStop: Double { get { s[42] } set { s[42] = newValue } }
    var sneer: Double { get { s[43] } set { s[43] = newValue } }
    var sad: Double { get { s[44] } set { s[44] = newValue } }
    var whisk: Double { get { s[45] } set { s[45] = newValue } }
    var smile: Double { get { s[46] } set { s[46] = newValue } }
    var lap: Double { get { s[47] } set { s[47] = newValue } }
    var pit: Double { get { s[48] } set { s[48] = newValue } }
    var toss: Double { get { s[49] } set { s[49] = newValue } }
    var fol: Double { get { s[50] } set { s[50] = newValue } }
    var aim: Double { get { s[51] } set { s[51] = newValue } }
    var sip: Double { get { s[52] } set { s[52] = newValue } }
    var limp: Double { get { s[53] } set { s[53] = newValue } }
    var ring: Double { get { s[54] } set { s[54] = newValue } }
    var puff: Double { get { s[55] } set { s[55] = newValue } }
    var rip: Double { get { s[56] } set { s[56] = newValue } }
    var sit: Double { get { s[57] } set { s[57] = newValue } }
    var cmp: Double { get { s[58] } set { s[58] = newValue } }
    var tuck: Double { get { s[59] } set { s[59] = newValue } }
    var rump: Double { get { s[60] } set { s[60] = newValue } }
    var hdx: Double { get { s[61] } set { s[61] = newValue } }
    var hdy: Double { get { s[62] } set { s[62] = newValue } }
    var roll: Double { get { s[63] } set { s[63] = newValue } }
    var happy: Double { get { s[64] } set { s[64] = newValue } }
    var mad: Double { get { s[65] } set { s[65] = newValue } }
    var squint: Double { get { s[66] } set { s[66] = newValue } }
    var yawn: Double { get { s[67] } set { s[67] = newValue } }
    var tongue: Double { get { s[68] } set { s[68] = newValue } }
    var nose: Double { get { s[69] } set { s[69] = newValue } }
    var flatA: Double { get { s[70] } set { s[70] = newValue } }
    var flatB: Double { get { s[71] } set { s[71] = newValue } }
    var lash: Double { get { s[72] } set { s[72] = newValue } }
    var tailF: Double { get { s[73] } set { s[73] = newValue } }
    var pad: Double { get { s[74] } set { s[74] = newValue } }
    var pup: Double { get { s[75] } set { s[75] = newValue } }
    var tip: Double { get { s[76] } set { s[76] = newValue } }
    var flop: Double { get { s[77] } set { s[77] = newValue } }
    var hug: Double { get { s[78] } set { s[78] = newValue } }
    var kick: Double { get { s[79] } set { s[79] = newValue } }
    var jig: Double { get { s[80] } set { s[80] = newValue } }
    var n0: Double { get { s[81] } set { s[81] = newValue } }
    var nx: Double { get { s[82] } set { s[82] = newValue } }
    var ny: Double { get { s[83] } set { s[83] = newValue } }
    var nr: Double { get { s[84] } set { s[84] = newValue } }
    var nk: Double { get { s[85] } set { s[85] = newValue } }
    var f0: Double { get { s[86] } set { s[86] = newValue } }
    var fx: Double { get { s[87] } set { s[87] = newValue } }
    var fy: Double { get { s[88] } set { s[88] = newValue } }
    var fr: Double { get { s[89] } set { s[89] = newValue } }
    var fk: Double { get { s[90] } set { s[90] = newValue } }
    var k0: Double { get { s[91] } set { s[91] = newValue } }
    var kx: Double { get { s[92] } set { s[92] = newValue } }
    var ky: Double { get { s[93] } set { s[93] = newValue } }
    var kr: Double { get { s[94] } set { s[94] = newValue } }
    var kk: Double { get { s[95] } set { s[95] = newValue } }
    var va: Double { get { s[96] } set { s[96] = newValue } }
    var vs: Double { get { s[97] } set { s[97] = newValue } }
    var vb: Double { get { s[98] } set { s[98] = newValue } }
    var vh: Double { get { s[99] } set { s[99] = newValue } }
    var vl: Double { get { s[100] } set { s[100] = newValue } }
    var low: Double { get { s[101] } set { s[101] = newValue } }
    var rise: Double { get { s[102] } set { s[102] = newValue } }
    var loom: Double { get { s[103] } set { s[103] = newValue } }
    var lay: Double { get { s[104] } set { s[104] = newValue } }
    var turnC: Double { get { s[105] } set { s[105] = newValue } }
    var turnP: Double { get { s[106] } set { s[106] = newValue } }
    var wag: Double { get { s[107] } set { s[107] = newValue } }
    var onF: Double { get { s[108] } set { s[108] = newValue } }
    var ofF: Double { get { s[109] } set { s[109] = newValue } }
    var onH: Double { get { s[110] } set { s[110] = newValue } }
    var ofH: Double { get { s[111] } set { s[111] = newValue } }
    var onB: Double { get { s[112] } set { s[112] = newValue } }
    var ofB: Double { get { s[113] } set { s[113] = newValue } }
    var toe: Double { get { s[114] } set { s[114] = newValue } }
    var flopB: Double { get { s[115] } set { s[115] = newValue } }
    var flopH: Double { get { s[116] } set { s[116] = newValue } }
    var loaf: Double { get { s[117] } set { s[117] = newValue } }
    var att: Double { get { s[118] } set { s[118] = newValue } }
    var still: Double { get { s[119] } set { s[119] = newValue } }
    var chin: Double { get { s[120] } set { s[120] = newValue } }
}
/// 全部轨道
public final class Tracks {
    let all: [Track]
    init(_ v: [Ch: Double]) { all = (0..<Ch.tracks).map { Track(v[Ch(rawValue: $0)!] ?? 0) } }
    subscript(_ c: Ch) -> Track { all[c.rawValue] }
    var x: Track { all[0] }
    var z: Track { all[1] }
    var yawC: Track { all[2] }
    var yawP: Track { all[3] }
    var yawH: Track { all[4] }
    var hC: Track { all[5] }
    var hP: Track { all[6] }
    var fl: Track { all[7] }
    var headF: Track { all[8] }
    var headU: Track { all[9] }
    var tilt: Track { all[10] }
    var look: Track { all[11] }
    var blink: Track { all[12] }
    var w: Track { all[13] }
    var h: Track { all[14] }
    var tail: Track { all[15] }
    var arch: Track { all[16] }
    var wig: Track { all[17] }
    var push: Track { all[18] }
    var tailIn: Track { all[19] }
    var gz: Track { all[20] }
    var gx: Track { all[21] }
    var snf: Track { all[22] }
    var hy: Track { all[23] }
    var wCx: Track { all[24] }
    var wCz: Track { all[25] }
    var wPx: Track { all[26] }
    var wPz: Track { all[27] }
    var dC: Track { all[28] }
    var dP: Track { all[29] }
    var ex: Track { all[30] }
    var ey: Track { all[31] }
    var nod: Track { all[32] }
    var aYou: Track { all[33] }
    var aX: Track { all[34] }
    var aY: Track { all[35] }
    var aH: Track { all[36] }
    var aE: Track { all[37] }
    var mTail: Track { all[38] }
    var mLid: Track { all[39] }
    var mEar: Track { all[40] }
    var mHead: Track { all[41] }
    var mStop: Track { all[42] }
    var sneer: Track { all[43] }
    var sad: Track { all[44] }
    var whisk: Track { all[45] }
    var smile: Track { all[46] }
    var lap: Track { all[47] }
    var pit: Track { all[48] }
    var toss: Track { all[49] }
    var fol: Track { all[50] }
    var aim: Track { all[51] }
    var sip: Track { all[52] }
    var limp: Track { all[53] }
    var ring: Track { all[54] }
    var puff: Track { all[55] }
    var rip: Track { all[56] }
    var sit: Track { all[57] }
    var cmp: Track { all[58] }
    var tuck: Track { all[59] }
    var rump: Track { all[60] }
    var hdx: Track { all[61] }
    var hdy: Track { all[62] }
    var roll: Track { all[63] }
    var happy: Track { all[64] }
    var mad: Track { all[65] }
    var squint: Track { all[66] }
    var yawn: Track { all[67] }
    var tongue: Track { all[68] }
    var nose: Track { all[69] }
    var flatA: Track { all[70] }
    var flatB: Track { all[71] }
    var lash: Track { all[72] }
    var tailF: Track { all[73] }
    var pad: Track { all[74] }
    var pup: Track { all[75] }
    var tip: Track { all[76] }
    var flop: Track { all[77] }
    var hug: Track { all[78] }
    var kick: Track { all[79] }
    var jig: Track { all[80] }
    var n0: Track { all[81] }
    var nx: Track { all[82] }
    var ny: Track { all[83] }
    var nr: Track { all[84] }
    var nk: Track { all[85] }
    var f0: Track { all[86] }
    var fx: Track { all[87] }
    var fy: Track { all[88] }
    var fr: Track { all[89] }
    var fk: Track { all[90] }
    var k0: Track { all[91] }
    var kx: Track { all[92] }
    var ky: Track { all[93] }
    var kr: Track { all[94] }
    var kk: Track { all[95] }
    var va: Track { all[96] }
    var vs: Track { all[97] }
    var vb: Track { all[98] }
    var vh: Track { all[99] }
    var vl: Track { all[100] }
    var low: Track { all[101] }
    var rise: Track { all[102] }
    var loom: Track { all[103] }
    var lay: Track { all[104] }
    var turnC: Track { all[105] }
    var turnP: Track { all[106] }
    var wag: Track { all[107] }
    var onF: Track { all[108] }
    var ofF: Track { all[109] }
    var onH: Track { all[110] }
    var ofH: Track { all[111] }
    var onB: Track { all[112] }
    var ofB: Track { all[113] }
    var toe: Track { all[114] }
}
