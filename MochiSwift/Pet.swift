import SwiftUI
import WidgetKit
import AppIntents
import ActivityKit

/// 点一下：记下时刻，头顶冒一颗心。录像不停，他接着做他的事
struct Pat:AppIntent {
    static var title:LocalizedStringResource="叫一声皮克斯"
    func perform() async throws -> some IntentResult {
        Pix.pat()
        return .result()
    }
}
struct Moment:TimelineEntry {
    let date:Date
    let cut:Cut?
}

struct PetView:View {
    let item:Moment
    var body:some View {
        Button(intent:Pat()) {Color.white.opacity(0.004).frame(maxWidth:.infinity,maxHeight:.infinity).contentShape(Rectangle())}
            .buttonStyle(.plain).accessibilityLabel("皮克斯。轻点叫他")
            .containerBackground(for:.widget) {if let c=item.cut {RoomScene(cut:c)} else {Color(red:0.95,green:0.91,blue:0.84)}}
    }
}
struct Clock:TimelineProvider {
    func placeholder(in c:Context)->Moment {Moment(date:.now,cut:Reel.cuts(from:.now,seconds:1,left:Pix.left()).first)}
    func getSnapshot(in c:Context,completion:@escaping(Moment)->Void) {completion(placeholder(in:c))}
    func getTimeline(in c:Context,completion:@escaping(Timeline<Moment>)->Void) {
        let now=Date.now,tap=Date(timeIntervalSince1970:Pix.store.double(forKey:Pix.tapped))
        var list=Reel.cuts(from:now,seconds:5400,left:Pix.left())
        if now.timeIntervalSince(tap)<4,let cut=list.first { // 心只多加一条，两秒后同一段片子、没有心
            list[0].heart=Reel.crown(cut,at:now)
            var next=cut;next.date=now.addingTimeInterval(2)
            if list.count<2 || list[1].date>next.date {list.insert(next,at:1)}
        }
        completion(Timeline(entries:list.map {Moment(date:$0.date,cut:$0)},policy:.atEnd))
    }
}
/// 灵动岛和锁屏上的他。平时待着的和到点叫你的是同一个样子，只是点开去的地方不同
private func lock(_ l:Look,_ since:Date,_ to:String?=nil)->some View {Nook(look:l,since:since).padding(.horizontal,18).padding(.vertical,10).activityBackgroundTint(.black).widgetURL(URL(string:"pix://\(to ?? "")"))}
private func isle(_ l:Look,_ since:Date,_ to:String?=nil)->DynamicIsland {
    DynamicIsland { // 边距用系统默认的：自己设成 0，它照样切掉四周 14 点
        DynamicIslandExpandedRegion(.leading) {Name()}
        DynamicIslandExpandedRegion(.bottom) {Nook(look:l,since:since)}
    } compactLeading: {Front(look:l)} compactTrailing: {Tail(since:since)} minimal: {Front(look:l)}.widgetURL(URL(string:"pix://\(to ?? "")"))
}
struct Beside:Widget {var body:some WidgetConfiguration {ActivityConfiguration(for:Stay.self) {lock($0.state,$0.attributes.since)} dynamicIsland: {isle($0.state,$0.attributes.since)}}}
struct Call:Widget {var body:some WidgetConfiguration {ActivityConfiguration(for:Card.self) {lock($0.state,$0.attributes.at,$0.attributes.opens)} dynamicIsland: {isle($0.state,$0.attributes.at,$0.attributes.opens)}}}
@main struct Pets:WidgetBundle {var body:some Widget {Pet();Beside();Call()}}
struct Pet:Widget {
    var body:some WidgetConfiguration {
        StaticConfiguration(kind:"Mochi",provider:Clock()) {PetView(item:$0)}
            .configurationDisplayName("皮克斯").description("他过他的日子。轻点叫他一声。").supportedFamilies([.systemSmall,.systemMedium,.systemLarge]).contentMarginsDisabled()
    }
}
