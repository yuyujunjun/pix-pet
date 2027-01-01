import PixRoom
import SwiftUI

/// 厨房：他想吃的那道菜。先列买什么，再列怎么做。不想吃就换一道，没有问答
struct Kitchen:View {
    let player:Player, made:()->Void
    @State private var n=Cue.day(.now)
    @State private var cook=false
    @State private var side=false
    @AppStorage("pix.kitchen.got") private var got="" // 哪道菜，已经拿了哪几样：出去买一圈回来还在
    private let ink=Color(red:0.2,green:0.16,blue:0.12),green=Color(red:0.18,green:0.43,blue:0.37)
    private var dish:Dish {Menu.all[n % Menu.all.count]}
    private var have:Set<String> {let p=got.components(separatedBy:"|");return p.first==dish.name ? Set(p.dropFirst()):[]}
    init(_ p:Player,cook:Bool=false,made:@escaping ()->Void) {player=p;self.made=made;_cook=State(initialValue:cook)}

    var body:some View {
        GeometryReader {g in
            VStack(alignment:.leading,spacing:0) {
                if !Menu.all.isEmpty {card.frame(height:g.size.height*0.6)}
                Spacer(minLength:0)
            }.padding(.horizontal,10)
        }.foregroundStyle(ink).environment(\.colorScheme,.light)
    }
    private var card:some View {
        VStack(alignment:.leading,spacing:12) {
            VStack(alignment:.leading,spacing:2) {
                Text("我想吃").font(.subheadline).opacity(0.6)
                Text(dish.name).font(.system(size:26,weight:.bold,design:.rounded)).minimumScaleFactor(0.7).lineLimit(1)
                Text("两人份，\(dish.time)").font(.subheadline).opacity(0.6)
            }
            Picker("",selection:$cook) {Text("买什么").tag(false);Text("怎么做").tag(true)}.pickerStyle(.segmented).labelsHidden()
            ScrollView {VStack(alignment:.leading,spacing:12) {if cook {how} else {shop}}.frame(maxWidth:.infinity,alignment:.leading)}
            HStack {
                Button("换一道") {n+=1;cook=false;player.ask("lookYou")}.buttonStyle(.bordered)
                Spacer()
                Button(cook ? "做好了":"开始做") {if cook {made();player.ask("belly")};cook=true}.buttonStyle(.borderedProminent).tint(green)
            }
        }.padding(16).background(Color(red:1,green:0.985,blue:0.95),in:.rect(cornerRadius:22))
            .simultaneousGesture(DragGesture(minimumDistance:16,coordinateSpace:.global).onChanged {let d=$0.translation;if side || abs(d.width)>1.6*abs(d.height) {side=true;player.slide.follow(d.width)}}.onEnded {if side {side=false;player.slide.release($0.velocity.width)}}) // 在菜谱上横着滑也换房间
    }
    @ViewBuilder private var shop:some View {
        ForEach(dish.items.filter {!$0.home},id:\.self) {i in
            let on=have.contains(i.name)
            Button {var h=have;if on {h.remove(i.name)} else {h.insert(i.name)};got=([dish.name]+h.sorted()).joined(separator:"|")} label: {
                HStack(alignment:.firstTextBaseline,spacing:10) {
                    Image(systemName:on ? "checkmark.circle.fill":"circle").font(.title3).foregroundStyle(green)
                    VStack(alignment:.leading,spacing:2) {
                        Text("\(i.name)  \(i.much)").font(.headline)
                        Text(i.en).font(.subheadline)
                        if let s=i.swap {Text(i.tamimi ? "Tamimi 有；没有就换\(s)":"没有就换\(s)").font(.footnote).opacity(0.6)} else if i.tamimi {Text("Tamimi 有").font(.footnote).opacity(0.6)}
                    }
                }.opacity(on ? 0.45:1).contentShape(.rect)
            }.buttonStyle(.plain)
        }
        Divider()
        Text("家里有就不用买").font(.subheadline).opacity(0.6)
        Text(dish.items.filter(\.home).map {"\($0.name) \($0.much)"}.joined(separator:"、")).font(.subheadline)
    }
    @ViewBuilder private var how:some View {
        ForEach(Array(dish.steps.enumerated()),id:\.offset) {k,s in HStack(alignment:.firstTextBaseline,spacing:10) {Text("\(k+1)").font(.headline).foregroundStyle(green).frame(width:18);Text(s).font(.body)}}
        Text("这份菜谱还没人试做过，咸淡和火候自己调一下。").font(.footnote).opacity(0.6)
    }
}
