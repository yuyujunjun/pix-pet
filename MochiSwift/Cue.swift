import Foundation

/// 到点要叫你的一件事。练习、番茄钟、提醒事项都是它，只是内容不同：多一件事就往表里放一条，怎么叫全在 Ring，这里和那里都不认得哪件是哪件
struct Cue:Codable,Hashable,Identifiable {
    /// 每天零点后第几分钟；或者只叫一次
    enum When:Codable,Hashable {case daily(Int), once(Date)}
    let id:String;var title:String, line:String, pose:String
    /// 每天换一句的写在这里，一天一句轮着来；空着就天天是 line
    var lines:[String]?=nil
    /// 点开去哪间，空着就是回屋子
    var opens:String?
    var when:When, on=true, done:Date?=nil
    /// 接下来该叫的几次。今天做过了，今天就不叫
    func times(_ now:Date,_ n:Int,_ cal:Calendar = .current)->[Date] {
        switch when {
        case .once(let t):return t>now && !over(t,cal) ? [t]:[]
        case .daily(let m):return (0...n).compactMap {cal.date(byAdding:.day,value:$0,to:now)}.compactMap {cal.date(bySettingHour:m/60,minute:m%60,second:0,of:$0)}.filter {$0>now && !over($0,cal)}.prefix(n).map {$0}
        }
    }
    func say(_ t:Date,_ cal:Calendar = .current)->String {guard let l=lines,!l.isEmpty else {return line};return l[Self.day(t,cal) % l.count]}
    /// 第几天，从 2027-01-01 数起。凌晨四点才算新的一天：半夜点开，还是傍晚说的那道菜
    static func day(_ t:Date,_ cal:Calendar = .current)->Int {max(0,cal.dateComponents([.day],from:cal.date(from:DateComponents(year:2027,month:1,day:1))!,to:cal.startOfDay(for:t.addingTimeInterval(-4*3600))).day!)}
    /// 这一次不用叫了：关掉了，或者做过了
    func over(_ t:Date,_ cal:Calendar = .current)->Bool {
        guard on else {return true};guard let done else {return false}
        if case .once=when {return true};return done>=cal.startOfDay(for:t)
    }
}
enum Cues {
    /// 本来就有的。字和样子以这里为准，时间、开关、做没做过以你改的为准
    static let first=[Cue(id:"gym",title:"跟皮克斯练一组",line:"他摆好架势了，来跟他练",pose:"gym",opens:"gym",when:.daily(21*60)),
                      Cue(id:"dish",title:"今天吃什么",line:"想想今天吃什么",pose:"love",lines:Menu.all.map {"我想吃\($0.name)了"},opens:"kitchen",when:.daily(16*60+30))]
    static func all(_ s:UserDefaults=Pix.store)->[Cue] {
        let kept=s.data(forKey:"pix.cues").flatMap {try? JSONDecoder().decode([Cue].self,from:$0)} ?? []
        return first.map {b in var c=b;if let k=kept.first(where:{$0.id==b.id}) {c.when=k.when;c.on=k.on;c.done=k.done};return c}+kept.filter {k in !first.contains {$0.id==k.id}}
    }
    static func keep(_ l:[Cue],_ s:UserDefaults=Pix.store) {s.set(try? JSONEncoder().encode(l),forKey:"pix.cues")}
}
