import Foundation

/// 他的存档，只有一份，App 和小组件读写的是同一份
enum Pix {
    static let key="pix.room.v1",tapped="pix.widget.tapped"
    static let store=UserDefaults(suiteName:"group.local.xjt.MochiCat1229") ?? .standard
    /// 你上次离开 App 时他的样子
    struct Left:Equatable {let at:Date, x:Double, h:Double, asleep:Bool, need:[String:Double]}
    static func left(_ s:UserDefaults=store)->Left? {
        guard let q=read(s),let at=q["at"] as? Double,let c=q["cat"] as? [String:Any],let x=c["x"] as? Double else {return nil}
        return Left(at:Date(timeIntervalSince1970:at/1000),x:x,h:c["h"] as? Double ?? 0,asleep:c["asleep"] as? Bool ?? false,need:c["need"] as? [String:Double] ?? [:])
    }
    /// 在小组件上摸他一下：和在 App 里摸一次一样，没那么想你了
    static func pat(_ s:UserDefaults=store) {
        s.set(Date.now.timeIntervalSince1970,forKey:tapped)
        guard var q=read(s),var c=q["cat"] as? [String:Any],var n=c["need"] as? [String:Any],let love=n["love"] as? Double else {return}
        n["love"]=max(0,love-0.2);c["need"]=n;q["cat"]=c
        if let d=try? JSONSerialization.data(withJSONObject:q),let t=String(data:d,encoding:.utf8) {s.set(t,forKey:key)}
    }
    private static func read(_ s:UserDefaults)->[String:Any]? {
        s.string(forKey:key).flatMap {try? JSONSerialization.jsonObject(with:Data($0.utf8)) as? [String:Any]}
    }
}
