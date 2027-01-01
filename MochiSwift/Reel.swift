import Foundation

/// 小组件的片子：他真过过的一分钟，头尾接得上，一圈一圈地放（reels.py）。标签是当时的样子：几点的光、想干嘛、在哪、睡了几成
struct Clip:Decodable {
    let name:String, hour:Double, need:String, place:String, nap:Double, x:Double
    /// 每张里他头顶在画的哪里
    let crown:[[Double]]
    var asleep:Bool {nap>0.8}
    static let all:[Clip]=load(Bundle.main.url(forResource:"reels",withExtension:"json",subdirectory:"Reel"))
    static func load(_ u:URL?)->[Clip] {u.flatMap {try? Data(contentsOf:$0)}.flatMap {try? JSONDecoder().decode([Clip].self,from:$0)} ?? []}
}

/// 屏幕上这一刻放什么：从 date 起放哪段。start 是这段从什么时候放起的
struct Cut:Equatable {
    var date:Date, clip:String, start:Date, asleep=false
    /// 你刚点过他：头顶冒一颗心，在画的哪里。片子照放，他手头的事不打断
    var heart:CGPoint?
}

enum Reel {
    static let width=2100.0, height=1620.0  // 一张画多宽多高
    private static func dice(_ n:Int)->Double {var z=UInt64(bitPattern:Int64(n)) &* 0x9E3779B97F4A7C15;z=(z^(z>>30)) &* 0xBF58476D1CE4E5B9;z=(z^(z>>27)) &* 0x94D049BB133111EB;return Double((z^(z>>31))>>11)/Double(1<<53)}
    /// 这个钟点是哪种光
    static func light(_ hour:Int)->Double {switch hour {case 8..<17:13; case 6..<8,17..<20:18.5; default:22}}
    /// 猫一天多半在睡：每二十分钟定一次，清晨、傍晚醒着的时候多
    static func sleeping(_ t:Date,_ hour:Int)->Bool {
        let p:Double;switch hour {case 0..<5:p=0.8; case 5..<9,17..<22:p=0.3; default:p=0.55}
        return dice(Int(t.timeIntervalSince1970)/1200)<p
    }
    /// 从 from 起放的每一段。只看存档和钟点，谁来算、什么时候算都一样
    static func cuts(from:Date,seconds:Double,_ cal:Calendar = .current,left:Pix.Left?=nil,clips:[Clip]=Clip.all)->[Cut] {
        guard !clips.isEmpty else {return []}
        var c=cal.date(bySettingHour:4,minute:0,second:0,of:from)!;if c>from {c=cal.date(byAdding:.day,value:-1,to:c)!}
        let saved=left.flatMap {$0.at<=from && from.timeIntervalSince($0.at)<86400 ? $0:nil};if let q=saved {c=q.at} // 接着你离开 App 的那一刻往下排
        var shown:[String:Int]=[:],out:[Cut]=[],n=0;let end=from.addingTimeInterval(seconds)
        while c<end {
            let hour=cal.component(.hour,from:c),since=saved.map {c.timeIntervalSince($0.at)},nap=since.map {$0<1200} == true ? saved!.asleep:sleeping(c,hour)
            func want(_ k:Clip)->Double {
                var w=(k.hour==light(hour) ? 0:-4)+(k.asleep==nap ? 0:-8)+dice(n &* 131 &+ k.name.hashed)
                if let q=saved,let s=since {w+=1.5*(q.need[k.need] ?? 0)*exp(-s/7200);if n==0 {w-=min(1.5,abs(k.x-q.x)/1500)}} // 他走之前最想干嘛，慢慢就不作数了；头一段尽量在他待的地方
                if let m=shown[k.name] {w-=6/Double(n-m)} // 刚放过的往后排
                return w
            }
            let k=clips.max {want($0)<want($1)}!,e=c.addingTimeInterval(k.asleep ? 600:180);shown[k.name]=n;n+=1
            if e>from {out.append(Cut(date:max(c,from),clip:k.name,start:c,asleep:k.asleep))};c=e
        }
        return out
    }
    /// 你点他的那一刻，他头顶在画的哪里
    /// 取景对着哪：左右对着他待得最久的地方，头顶也不切掉。w、h 是露出来多大一块
    static func aim(_ name:String,_ w:Double,_ h:Double,clips:[Clip]=Clip.all)->CGPoint {
        let c=clips.first {$0.name==name}?.crown ?? [],x=c.map {$0[0]}.sorted(),y=c.map {$0[1]}.sorted();guard !c.isEmpty else {return CGPoint(x:width/2,y:min(height-h/2,max(h/2,1050)))}
        return CGPoint(x:min(width-w/2,max(w/2,x[x.count/2])),y:min(height-h/2,max(h/2,min(1050,y[y.count/2]-60+h/2))))
    }
    static func crown(_ c:Cut,at t:Date,clips:[Clip]=Clip.all)->CGPoint? {
        guard let k=clips.first(where:{$0.name==c.clip}),!k.crown.isEmpty else {return nil}
        let q=k.crown[max(0,Int(t.timeIntervalSince(c.start)*4))%k.crown.count];return CGPoint(x:min(width-500,max(500,q[0])),y:max(620,q[1]))
    }
}
private extension String {var hashed:Int {utf8.reduce(7) {$0 &* 31 &+ Int($1)}}}
