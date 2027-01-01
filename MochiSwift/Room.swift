import AVFAudio
import CoreMotion
import PixArt
import PixRoom
import SwiftUI
import WidgetKit

/// 整间屋子都是原生画的。存档在和小组件共用的那一份里
private final class Host {
    let room:PixRoom.Room, view:RoomView, player:Player; private var since=Date.now
    private let motion=CMMotionManager();private var felt=Sway(),last:TimeInterval?
    init() {
        if Pix.store.string(forKey:Pix.key)==nil,let old=UserDefaults.standard.string(forKey:Pix.key) {Pix.store.set(old,forKey:Pix.key)} // 搬到和小组件共用的地方
        room=PixRoom.Room(Host.kept(),voices:Bundle.main.url(forResource:"voice",withExtension:nil))
        player=Player(room);view=RoomView(player)
        let soft=UIImpactFeedbackGenerator(style:.soft)
        player.tapped={[weak self] in if $0=="feather" {self?.play(true)}}
        let hum=UIImpactFeedbackGenerator(style:.medium);player.tick={k in DispatchQueue.main.async {hum.impactOccurred(intensity:k)}}
        player.finished={DispatchQueue.main.async {Ring.done("gym")}}
        room.buzz={soft.impactOccurred(intensity:$0 == .stroke ? 0.35:0.7)}
    }
    static func kept()->PixRoom.Room.Save? {Pix.store.string(forKey:Pix.key).flatMap {try? JSONDecoder().decode(PixRoom.Room.Save.self,from:Data($0.utf8))}}
    func save() {if let d=player.sync({room.save()}),let s=String(data:d,encoding:.utf8) {Pix.store.set(s,forKey:Pix.key)}}
    /// 离开：画和声音都停（inactive 时已经存好），小组件从他此刻的样子接着放
    /// 他想玩：羽毛已经垂在他跟前，你一动它就动。蹲下、站起、往两边迈都算。半分钟没动，或者碰了屏幕，就收起来
    func play(_ on:Bool) {
        motion.stopDeviceMotionUpdates();last=nil;felt=Sway();guard on,motion.isDeviceMotionAvailable else {player.sway(false);return}
        player.sway(true);motion.deviceMotionUpdateInterval=1.0/60
        motion.startDeviceMotionUpdates(to:.main) {[weak self] m,_ in
            guard let self,let m else {return};let a=m.userAcceleration,g=m.gravity,dt=last.map {m.timestamp-$0} ?? 0;last=m.timestamp
            let n=max(0.2,hypot(g.x,g.y)),q=felt.feel(up:-(a.x*g.x+a.y*g.y+a.z*g.z)*9.81,side:(a.y*g.x-a.x*g.y)/n*9.81,dt) // 往上：逆着重力；往右：在屏幕这个面里和重力垂直
            if !player.sync({self.room.sway(x:q.x,h:q.h);return self.room.swaying}) || felt.still>30 {play(false)}
        }
    }
    /// 刚打开时他要是正想玩，就直接来找你
    func invite() {if player.slide.at == .home,player.sync({!room.body.asleep && (room.cat.need[.fun] ?? 0)>0.45}) {play(true)}}
    func leave() {play(false);player.practice(false);view.pause(true);room.ear.stop();WidgetCenter.shared.reloadAllTimelines()}
    /// 记这一回跑得怎样。一开始离开就记：从后台上滑关掉时，系统不会再给机会
    func note() {save();let r=player.report(),c=player.cost,t=max(1,Date.now.timeIntervalSince(since)) // 开着多久、每秒画几帧、最长隔多久、迟到几次、一帧各花多少
        Pix.store.set(String(format:"开了 %.0f 秒，每秒算 %.1f 画 %.1f，最长隔 %.0f 毫秒，迟到 %d 次；想 %.2f 姿势 %.2f 备画 %.2f 交图 %.2f 毫秒",t,Double(r.beat)/t,Double(r.shown)/t,r.worst,r.late,c.think,c.pose,c.stage,c.cat),forKey:"pix.pace")
        Pix.store.set("\(room.ear.state)，响动 \(room.ear.heard) 次，媒体音量 \(AVAudioSession.sharedInstance().outputVolume)",forKey:"pix.sound");since = .now}
    /// 回来：你在小组件上可能碰过他，按共用的那份接着过
    func back() {since = .now;_=player.report();if let s=Host.kept() {player.sync {room.back(s)}};view.pause(false);invite()}
}
private struct Stage:UIViewRepresentable {
    let host:Host
    func makeUIView(context:Context)->RoomView {host.view}
    func updateUIView(_ v:RoomView,context:Context) {}
}
struct Room:View {
    @Environment(\.scenePhase) private var phase
    private static let one=Host()
    private var host:Host {Self.one}
    @State private var away=false
    @State private var go=false
    @State private var busy=false
    @State private var list=false
    private var slide:Slide {host.player.slide}
    @ViewBuilder private func inside(_ p:Place)->some View {
        switch p {
        case .home:Bell {list=true}.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomLeading).padding(.leading,16).padding(.bottom,40).ignoresSafeArea()
        case .kitchen:Kitchen(host.player,made:{Ring.done("dish")}).padding(.top,66)
        case .gym:CoachView(host.player,$busy,go:$go)
        }
    }
    var body:some View {
        GeometryReader {g in ZStack {
            Stage(host:host).ignoresSafeArea()
            ForEach(Place.allCases,id:\.self) {p in if let x=slide.offset(p) {inside(p).offset(x:x*g.size.width)}} // 每间自己的东西跟着那间一起滑
            if !busy {VStack {Doors(slide:slide);Spacer()}.padding(.top,6)}
        }}
            .sheet(isPresented:$list) {CueList(player:host.player)}
            .task(id:slide.at) {while slide.at != .home,!Task.isCancelled {try? await Task.sleep(for:.seconds(.random(in:6...11)));if !Task.isCancelled {host.player.ask(["lookYou","slowBlink","sniff","lickPaw","around"].randomElement()!)}}} // 在别的屋子里他陪着你，不挡事
            .onChange(of:slide.at) {UIImpactFeedbackGenerator(style:.soft).impactOccurred();if slide.at != .home {host.play(false)}}
            .onOpenURL {Door.shared.to=$0.host()}
            .onChange(of:Door.shared.to,initial:true) {_,to in
                let p=to.flatMap {Place(rawValue:$0)};Door.shared.to=nil;if let p {list=false;slide.jump(p);go=p == .gym} // 从练习的卡片点进来，直接开始
            }
            .task {while !Task.isCancelled {try? await Task.sleep(for:.seconds(10));if !away {host.save()}}} // 被系统直接关掉也最多丢十秒
            .onAppear {host.invite()}
            .onChange(of:phase) {_,now in
                if now == .background {away=true;busy=false;host.leave()}
                if now == .inactive,!away {host.note();Task {await Power.look(come:false)}} // 你要走了：照他此刻的样子待在岛上
                if now == .active {if away {away=false;host.back()};Ring.sync();Task {await Power.look(come:false)}}
            }
            .onReceive(NotificationCenter.default.publisher(for:UIDevice.batteryStateDidChangeNotification)) {_ in Task {await Power.look(come:false)}}
    }
}
