import SwiftUI

/// 他此刻什么样：放哪段小片子，一句话说他在干嘛，爪子跟前有没有电池。plug：nil 没有，on 在充，full 满了，off 刚拔
struct Look:Codable,Hashable {
    let pose:String, line:String;var plug:String?
    /// 定他什么样要看的几样。want 是他这会儿最想要什么，从 App 的存档里来
    struct Now {let level:Double, plugged:Bool, asleep:Bool, hour:Int, want:String}
    /// 充不充电都用这一张表，充电只是跟前多块电池。加一种情形就加一行，从上往下第一个对上的算
    private static let all:[(when:(Now)->Bool,look:Look)]=[
        ({$0.plugged && $0.level>=0.95},Look(pose:"full",line:"充好了，他也精神了")),
        ({$0.asleep || $0.hour<6 || $0.hour>=23},Look(pose:"sleep",line:"睡着了，别吵他")),
        ({["sleep","rest"].contains($0.want)},Look(pose:"drowsy",line:"犯困，懒得动")),
        ({["fun","food"].contains($0.want)},Look(pose:"play",line:"闲不住，想玩")),
        ({["curious","safe","thirst"].contains($0.want)},Look(pose:"curious",line:"东看看，西闻闻")),
        ({$0.want=="love"},Look(pose:"love",line:"黏人，想你陪他")),
        ({$0.want=="clean"},Look(pose:"clean",line:"忙着收拾自己")),
        ({_ in true},Look(pose:"drowsy",line:"没什么事，歇着")),
    ]
    static let unplugged=Look(pose:"look",line:"线拔了，他抬头看你",plug:"off")
    static func now(_ n:Now)->Look {var l=all.first {$0.when(n)}!.look;l.plug=n.plugged ? (n.level>=0.95 ? "full":"on"):nil;return l}
    /// 小岛和锁屏用的不动的图
    var still:String {["sleep":"curl","full":"stretch","look":"lookYou","gym":"lookYou"][pose] ?? "loaf"}
}

/// 从包里拿一张定妆照，都是同一个比例拍的。part 要哪一种：整只、黑毛提亮了、放在岛上用的、小岛上只露前半身的。scale 是一个像素画多大，高过 tall 就缩到 tall
struct Portrait:View {
    enum Part:String {case whole="", isle="-isle", front="-front"}
    #if os(iOS)
    typealias Photo=UIImage
    #else
    typealias Photo=NSImage
    #endif
    let pose:String;var part=Part.whole,scale=1.0,tall=CGFloat.infinity
    var body:some View {
        if let u=Bundle.main.url(forResource:pose+part.rawValue,withExtension:"png",subdirectory:"Look"),let d=try? Data(contentsOf:u),let q=Photo(data:d) {
            let k=min(scale,tall/q.size.height);picture(q).frame(width:q.size.width*k,height:q.size.height*k)
        }
    }
    private func picture(_ q:Photo)->some View {
        #if os(iOS)
        Image(uiImage:q).resizable().scaledToFit()
        #else
        Image(nsImage:q).resizable().scaledToFit()
        #endif
    }
}

/// 小岛就是他的身子，也像一道幕帘：左边探出头和前胸，右边伸出尾巴
struct Front:View {let look:Look;var body:some View {Portrait(pose:look.still,part:.front,tall:34)}}
struct Tail:View {
    let since:Date
    var body:some View {
        Loop(name:"PixTail",since:since,w:40,h:34,calm:true) // 常驻的就它，一秒两张省电
            .overlay {Rectangle().fill(LinearGradient(stops:[.init(color:.black,location:0.05),.init(color:.black.opacity(0),location:0.6)],startPoint:.leading,endPoint:.trailing))} // 根部在幕帘后面
            .clipShape(UnevenRoundedRectangle(bottomTrailingRadius:17,topTrailingRadius:17))
    }
}
/// 十秒一圈、一秒四张的小片子，画在字体里（loop.py），跟着系统的计时自己走。底是黑的
struct Loop:View {
    let name:String, since:Date, w:Double, h:Double;var moving=true,calm=false // calm：一秒两张就够的
    @Environment(\.isLuminanceReduced) private var dim // 息屏常亮时停住，省电

    var body:some View {
        ZStack {
            if moving && !dim {beat("Base",0.5);four(0);four(4).mask(beat("Odd",0))} else {Text(verbatim:"\u{e000}").font(.custom(name+"Base",fixedSize:h)).lineLimit(1).frame(width:w,height:h,alignment:.top)}
        }.frame(width:w,height:h).clipped().transaction {$0.animation=nil;$0.disablesAnimations=true}
    }
    private func four(_ n:Int)->some View {ZStack {ForEach(calm ? [n,n+2]:Array(n..<n+4),id:\.self) {beat("\($0)",Double($0)/4)}}}
    private func beat(_ part:String,_ late:Double)->some View {
        Text(since.addingTimeInterval(late-20),style:.timer).environment(\.locale,Locale(identifier:"en_US_POSIX")).font(.custom(name+part,fixedSize:h)).lineLimit(1)
            .multilineTextAlignment(.trailing).frame(width:w*8,height:h,alignment:.topTrailing).frame(width:w,height:h,alignment:.topTrailing) // 贴着顶边：系统有时把计时的行高多加一截，居中就会被顶上去
            .clipped().contentTransition(.identity)
    }
    /// 每段多宽多高，films.py 写的
    static let sizes:[String:[Double]]=Bundle.main.url(forResource:"films",withExtension:"json",subdirectory:"Look").flatMap {try? Data(contentsOf:$0)}.flatMap {try? JSONDecoder().decode([String:[Double]].self,from:$0)} ?? [:]
    init(name:String,since:Date,w:Double,h:Double,calm:Bool=false) {self.name=name;self.since=since;self.w=w;self.h=h;self.calm=calm}
    init?(film:String,since:Date,moving:Bool=true) {guard let s=Self.sizes[film] else {return nil};self.init(name:"PixF"+film,since:since,w:s[0],h:s[1]);self.moving=moving;calm=film=="sleep" || film=="cell"} // 睡着只剩呼吸；电池半秒才变一次
}

/// 灵动岛展开时摄像头左边的名字。系统把内容的四角也切圆，贴着角的字会缺一块，所以往里让 8 点
struct Name:View {var body:some View {Text("皮克斯").font(.system(size:15,weight:.semibold)).foregroundStyle(.white).padding(.leading,8)}}
/// 摄像头下面，锁屏上也是这一块：黑就是底。左边一句话，右边他。充电时线从左边黑里伸进来，插在他爪子跟前的电池上；拔了，线头就从电池上脱开
struct Nook:View {
    let look:Look, since:Date
    var body:some View {
        HStack(alignment:.bottom,spacing:0) {
            VStack(alignment:.leading,spacing:6) {
                Text(look.line).font(.system(size:17,weight:.semibold)).lineLimit(2).minimumScaleFactor(0.8).padding(.leading,8).frame(maxHeight:.infinity,alignment:look.plug==nil ? .center:.bottom)
                if look.plug != nil {
                    Lead().stroke(LinearGradient(stops:[.init(color:.white.opacity(0),location:0),.init(color:.white,location:0.35)],startPoint:.leading,endPoint:.trailing),style:StrokeStyle(lineWidth:3,lineCap:.round,lineJoin:.round))
                        .frame(height:12).padding(.trailing,look.plug=="off" ? 14:-5).padding(.bottom,20)
                }
            }.foregroundStyle(.white).frame(maxWidth:.infinity,alignment:.leading)
            if look.plug != nil {Loop(film:"cell",since:since,moving:look.plug=="on")}
            if let him=Loop(film:look.pose,since:since) {him} else {Portrait(pose:look.still,part:.isle,scale:0.44,tall:90)}
        }.frame(height:Loop.sizes["cell"]?[1] ?? 96)
    }
}
/// 一截平放的充电线，插头朝右
private struct Lead:Shape {
    func path(in r:CGRect)->Path {
        var p=Path();let y=r.midY,x=r.maxX-22;p.move(to:CGPoint(x:r.minX,y:y));p.addCurve(to:CGPoint(x:x,y:y),control1:CGPoint(x:r.minX+r.width*0.3,y:r.minY-4),control2:CGPoint(x:r.minX+r.width*0.6,y:r.maxY+4))
        p.addRoundedRect(in:CGRect(x:x,y:y-5,width:14,height:10),cornerSize:CGSize(width:3,height:3));p.move(to:CGPoint(x:x+14,y:y));p.addLine(to:CGPoint(x:r.maxX,y:y));return p
    }
}
