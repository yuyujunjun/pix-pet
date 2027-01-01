import ActivityKit
import AppIntents
import UIKit

/// 看看电：插上、拔掉、快充满，都叫这一个。它自己去读电，再决定他什么样。不打开 App
struct Power:LiveActivityIntent {
    static var title:LocalizedStringResource="皮克斯看看电"
    static var description=IntentDescription("在“快捷指令”的自动化里选：充电器连上、断开时运行；电量高于 95% 时再运行一次。")
    func perform() async throws -> some IntentResult {await Power.look();return .result()}

    /// 正在演的那一段，和排在它后面的那一段。插一次电会被叫好几回，后来的都并进同一段，最多排一个
    @MainActor private static var now:Task<Void,Never>?,next:Task<Void,Never>?,wants=false,done=Date.distantPast
    /// 他一直在岛上，只对照一件事：手机在不在充电，他跟前有没有电池。对得上就不弹，叫多少次都一样。come 是自动化叫的，App 自己叫的不弹
    @MainActor static func look(come:Bool=true) async {
        wants=wants || come
        if let next {return await next.value}
        let before=now,t=Task {await before?.value;next=nil;let come=wants;wants=false;await settle(come)}
        now=t;next=t;await t.value
    }
    @MainActor private static func settle(_ come:Bool) async {
        let d=UIDevice.current,called=Date.now;d.isBatteryMonitoringEnabled=true
        func on()->Bool {d.batteryState == .charging || d.batteryState == .full}
        func wait(_ s:Double) async {try? await Task.sleep(for:.seconds(s))}
        for a in Activity<Stay>.activities where a.activityState != .active {await a.end(nil,dismissalPolicy:.immediate)} // 系统最多让他待八小时，到点收走的清掉
        var here=Activity<Stay>.activities.first {$0.activityState == .active}
        let charging=["on","full"].contains(here?.content.state.plug)
        if come,called.timeIntervalSince(done)>3 {for _ in 0..<15 where on() == charging {await wait(0.2)}} // 刚插刚拔时读到的可能还是旧的；刚办完又来叫的不用等
        let plugged=on();note("\(come ? "自动化":"App") 等了\(String(format:"%.1f",Date.now.timeIntervalSince(called)))秒",plugged,here != nil);defer {done = .now}
        func idle()->Look {
            let left=Pix.left(),want=(left?.need ?? [:]).max {$0.value<$1.value}?.key ?? ""
            return .now(.init(level:Double(d.batteryLevel),plugged:on(),asleep:left?.asleep ?? false,hour:Calendar.current.component(.hour,from:.now),want:want))
        }
        let front=UIApplication.shared.applicationState != .background
        if !plugged,charging,let here { // 拔了：抬头看你，等你看清了再去忙自己的
            await here.update(content(.unplugged),alertConfiguration:open(.unplugged))
            for _ in 0..<45 where !on() {await wait(0.2)} // 又插上了就不演完，马上让位
            if !on() {await here.update(content(idle()))}
            return
        }
        if !come,!front,plugged,!charging {return} // 刚插上、你又不在 App 里：留给自动化来弹，免得电池先悄悄出来了，弹不开
        let look=idle(),pop=plugged && (!charging && come || charging && look.plug=="full" && here?.content.state.plug=="on" && (7..<23).contains(Calendar.current.component(.hour,from:.now))) // 刚插上弹一下；充好了白天弹一下，夜里只换样子
        if front,!pop,let old=here,Date.now.timeIntervalSince(old.attributes.since)>3600 {await old.end(nil,dismissalPolicy:.immediate);here=nil} // 你来过了，八小时重新算
        if here==nil {
            guard come || front,ActivityAuthorizationInfo().areActivitiesEnabled else {return}
            here=try? Activity.request(attributes:Stay(since:.now-10*Double(Int.random(in:0..<6))),content:content(look)) // 要弹的话紧挨着弹，中间一隔开系统就亮两次。也不用 iOS 26 的约时间开始，要拖好几秒
            if here==nil {note("没来成",plugged,false)}
            if !pop {return}
        }
        if pop {await here?.update(content(look),alertConfiguration:open(look));note("弹开",true,true)} else if !come || look.plug != here?.content.state.plug {await here?.update(content(look))}
    }
    private static func content(_ l:Look)->ActivityContent<Look> {ActivityContent(state:l,staleDate:nil)}
    /// 让岛自己展开几秒。系统只在“提醒”时肯展开，所以带一段没有声音的声音
    private static func open(_ l:Look)->AlertConfiguration {AlertConfiguration(title:"皮克斯",body:"\(l.line)",sound:.named("silence.wav"))}
    /// 最近二十次是谁叫的、等了多久、当时在不在充电，出了问题好查
    private static func note(_ who:String,_ on:Bool,_ here:Bool) {
        let k="pix.power.log",l="\(Date.now.formatted(.iso8601)) \(who) \(on ? "在充":"没充") \(here ? "他在":"他不在")"
        Pix.store.set(((Pix.store.stringArray(forKey:k) ?? [])+[l]).suffix(20).map {$0},forKey:k)
    }
}
struct PixShortcuts:AppShortcutsProvider {
    static var appShortcuts:[AppShortcut] {AppShortcut(intent:Power(),phrases:["\(.applicationName)看看电"],shortTitle:"看看电",systemImageName:"bolt.fill")}
}
