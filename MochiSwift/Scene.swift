import SwiftUI

/// 字体里的一张画。固定的字直接写，会动的交给系统计时文本，一秒翻一张
struct Glyph:View {
    enum Say {case at(Int), since(Date)}
    let font:String, say:Say, size:CGFloat
    var body:some View {
        let w=size*Reel.width/Reel.height
        Group {
            switch say {
            case .at(let n):Text(verbatim:String(UnicodeScalar(n)!))
            case .since(let d):Text(d.addingTimeInterval(-600),style:.timer).environment(\.locale,Locale(identifier:"en_US_POSIX")) // 多算十分钟，读数总是 1M:SS
                    .multilineTextAlignment(.trailing).frame(width:w*8,height:size,alignment:.trailing) // 系统先按数字的宽度留地方，留够了才画得出来
            }
        }
        .font(.custom(font,fixedSize:size)).lineLimit(1)
        .frame(width:w,height:size,alignment:.trailing).clipped()
        .contentTransition(.identity).transaction {$0.animation=nil;$0.disablesAnimations=true}
    }
}

/// 一秒四张。计时文本一秒才翻一次，所以排八层，各晚四分之一秒：每层亮一秒、空一秒，后亮的整张盖住先亮的。
/// 绕回来时第一层要压过后四层，所以后四层只在单数秒露出来。每层都是完整的画，哪层晚到只是旧画面多停一下，不会花
struct Film:View {
    let font:String, start:Date, size:CGFloat;var calm=false // 睡着只剩呼吸，一秒两张就够：少一半计时，屏幕也少刷一半
    var body:some View {
        ZStack {
            Glyph(font:font,say:.since(start.addingTimeInterval(0.5)),size:size) // 垫底，一秒一张
            four(0)
            four(4).mask(Glyph(font:"PixBeat",say:.since(start),size:size))
        }
    }
    func four(_ n:Int)->some View {
        ZStack {ForEach(calm ? [0,2]:[0,1,2,3],id:\.self) {Glyph(font:"\(font)L\(n+$0)",say:.since(start.addingTimeInterval(Double($0)/4)),size:size)}}
    }
}

/// 猫和他身后的房间在同一张画里；小组件比画小，只露出中间一块
struct RoomScene:View {
    let cut:Cut;var clips=Clip.all
    var body:some View {
        GeometryReader { g in
            let tall=g.size.height/g.size.width,w=tall<0.7 ? Reel.width:min(1550,Reel.height/tall),k=g.size.width/w,h=w*tall
            let font="Pix"+cut.clip,size=Reel.height*k,at=Reel.aim(cut.clip,w,h,clips:clips)
            ZStack(alignment:.topLeading) {
                Film(font:font,start:cut.start,size:size,calm:cut.asleep)
                Image(systemName:"heart.fill").font(.system(size:150*k)).foregroundStyle(Color(red:0.92,green:0.42,blue:0.42))
                    .position(x:(cut.heart?.x ?? 0)*k,y:(cut.heart?.y ?? 0)*k).opacity(cut.heart==nil ? 0:1).frame(width:Reel.width*k,height:size) // 一直在，只是平时看不见：点一下不换任何部件
            }
            .transaction {$0.animation=nil;$0.disablesAnimations=true}
            .offset(x:(w/2-at.x)*k,y:(h/2-at.y)*k)
        }
        .background(Color(red:0.95,green:0.91,blue:0.84)) // 两块颜色的接缝里不露底
    }
}
