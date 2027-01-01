import PixArt
import PixRoom
import SwiftUI

/// 顶上三个小图：在哪间一眼看得出，点一下也能去。平时左右滑就行
struct Doors:View {
    let slide:Slide
    /// 这张小图亮几成：跟着手指一起过渡
    private func lit(_ p:Place)->Double {slide.offset(p).map {1-min(1,abs($0))} ?? 0}
    var body:some View {
        HStack(spacing:2) {ForEach(Place.allCases,id:\.self) {p in
            Button {slide.go(p)} label: {Badge(p.rawValue).frame(width:30,height:30).frame(width:54,height:44).background(Color(red:1,green:0.985,blue:0.95).opacity(lit(p)),in:.rect(cornerRadius:15)).opacity(0.6+0.4*lit(p)).contentShape(.rect)}
                .accessibilityLabel(p.name).accessibilityAddTraits(p == slide.at ? .isSelected:[])
        }}.buttonStyle(.plain).padding(4).background(Color(red:1,green:0.98,blue:0.94).opacity(0.55),in:.rect(cornerRadius:19))
    }
}
/// 左下角的猫铃铛，和玩具架一般高：提醒，还有不常动的那几样
struct Bell:View {
    let tap:()->Void
    var body:some View {
        Button(action:tap) {Badge("bell").frame(width:32,height:32).frame(width:48,height:48).background(Color(red:1,green:0.98,blue:0.94).opacity(0.88),in:.rect(cornerRadius:14))}.buttonStyle(.plain).accessibilityLabel("提醒和他的规矩")
    }
}
