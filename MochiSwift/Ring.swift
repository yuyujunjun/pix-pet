import ActivityKit
import PixRoom
import SwiftUI
import UserNotifications

/// 唯一负责叫你的地方：照着表，把系统里约好的改成和表一样。表变了、做完了、App 打开了，都只叫 sync
@MainActor enum Ring {
    private static var last:Task<Void,Never>?
    static func keep(_ l:[Cue]) {Cues.keep(l);sync()}
    /// 放一件进来，同名的换掉。番茄钟就是放一条 once
    static func put(_ c:Cue) {keep(Cues.all().filter {$0.id != c.id}+[c])}
    static func done(_ id:String) {keep(Cues.all().map {var c=$0;if c.id==id {c.done = .now};return c})}
    static func sync() {let before=last;last=Task {await before?.value;await settle()}}

    /// 一次只叫一声：最近几次约成锁屏上的卡片，它自己会响、会留在锁屏上；系统不肯再约的，就发普通通知
    private static func settle() async {
        let now=Date.now,cues=Cues.all(),center=UNUserNotificationCenter.current()
        let want=cues.flatMap {c in c.times(now,30).map {(c:c,at:$0)}}.sorted {$0.at<$1.at}.prefix(60)
        var carded:Set<String>=[],why=""
        for a in Activity<Card>.activities {
            let k=name(a.attributes.id,a.attributes.at),c=cues.first {$0.id==a.attributes.id}
            let fits=waiting(a) ? want.prefix(near).contains {name($0.c.id,$0.at)==k && look($0.c,$0.at)==a.content.state}:a.activityState == .active && c?.over(a.attributes.at)==false
            if fits {carded.insert(k)} else {await a.end(nil,dismissalPolicy:.immediate)}
        }
        if #available(iOS 26,*),ActivityAuthorizationInfo().areActivitiesEnabled {
            for w in want.prefix(near) where !carded.contains(name(w.c.id,w.at)) {
                do {
                    _=try Activity.request(attributes:Card(id:w.c.id,at:w.at,opens:w.c.opens),content:ActivityContent(state:look(w.c,w.at),staleDate:nil,relevanceScore:100),style:.standard,alertConfiguration:AlertConfiguration(title:"\(w.c.title)",body:"\(w.c.say(w.at))",sound:.default),start:w.at)
                    carded.insert(name(w.c.id,w.at))
                } catch {why="\(error)";break}
            }
        }
        let rest=want.filter {!carded.contains(name($0.c.id,$0.at))}
        if !rest.isEmpty {_=try? await center.requestAuthorization(options:[.alert,.sound])}
        center.removeAllPendingNotificationRequests()
        for w in rest {
            let n=UNMutableNotificationContent();n.title=w.c.title;n.body=w.c.say(w.at);n.sound = .default;n.threadIdentifier=w.c.id;n.userInfo=["opens":w.c.opens ?? ""]
            try? await center.add(UNNotificationRequest(identifier:name(w.c.id,w.at),content:n,trigger:UNCalendarNotificationTrigger(dateMatching:Calendar.current.dateComponents([.year,.month,.day,.hour,.minute,.second],from:w.at),repeats:false)))
        }
        let old=await center.deliveredNotifications().filter {n in cues.first {$0.id==n.request.content.threadIdentifier}?.over(n.date) != false}
        center.removeDeliveredNotifications(withIdentifiers:old.map(\.request.identifier))
        let pending=await center.pendingNotificationRequests().count,allowed=await center.notificationSettings().authorizationStatus.rawValue
        Pix.store.set("\(now.formatted(.iso8601)) 卡片 \(Activity<Card>.activities.map {"\($0.attributes.id) \($0.attributes.at.formatted(.iso8601)) \($0.activityState)"}) 通知 \(pending) 条，许可 \(allowed) \(why)",forKey:"pix.cue.log")
    }
    private static func waiting(_ a:Activity<Card>)->Bool {if #available(iOS 26,*) {return a.activityState == .pending};return false}
    private static func name(_ id:String,_ at:Date)->String {"\(id)|\(Int(at.timeIntervalSince1970))"}
    private static func look(_ c:Cue,_ at:Date)->Look {Look(pose:c.pose,line:c.say(at))}
    /// 约几张卡片。系统限制一个 App 同时有几张，留出他平时待着的那张
    private static let near=4
}
/// 从卡片或通知点进来，要去哪间。只有这一个门
@MainActor @Observable final class Door:NSObject,UNUserNotificationCenterDelegate {
    static let shared=Door();var to:String?
    nonisolated func userNotificationCenter(_ c:UNUserNotificationCenter,didReceive r:UNNotificationResponse) async {
        let k=r.notification.request.content.userInfo["opens"] as? String;await MainActor.run {to=k}
    }
    nonisolated func userNotificationCenter(_ c:UNUserNotificationCenter,willPresent n:UNNotification) async->UNNotificationPresentationOptions {[.banner,.sound,.list]}
}
/// 铃铛里的东西。表里有几件就列几件，开关和时间在这里改；下面是他的规矩
struct CueList:View {
    let player:Player
    @State private var all=Cues.all()
    var body:some View {
        Form {ForEach($all) {$c in Section {
            Toggle(c.title,isOn:$c.on)
            if c.on {DatePicker(daily(c) ? "每天":"时间",selection:Binding {date(c)} set: {c.when=daily(c) ? .daily(Calendar.current.component(.hour,from:$0)*60+Calendar.current.component(.minute,from:$0)):.once($0)},displayedComponents:daily(c) ? .hourAndMinute:[.date,.hourAndMinute])}
        }}
            Section("他的规矩") {Ways(player)}
        }.onChange(of:all) {_,l in Ring.keep(l)}.presentationDetents([.medium,.large])
    }
    private func daily(_ c:Cue)->Bool {if case .daily=c.when {return true};return false}
    private func date(_ c:Cue)->Date {switch c.when {case .once(let t):return t;case .daily(let m):return Calendar.current.date(bySettingHour:m/60,minute:m%60,second:0,of:.now) ?? .now}}
}
