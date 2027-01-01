// 录小组件的片子：一间没有屏幕的屋子，要哪一块拍哪一块
import CoreGraphics
import PixArt
import PixBody
import PixCore

public final class Lens {
    let room: Room, canvas: Canvas; private var sky: [Piece]?
    /// 只把猫和他的影子往旁边挪这么多：绕回来差的那一点，匀到每一张里
    public var slip = 0.0
    public init(_ r: Room) { room = r; canvas = Canvas(face: r.open ? 512 : 1024) }
    /// empty：没有猫，也没有能挪动的东西
    public func shoot(_ r: CGRect, px: Double, empty: Bool = false) -> CGImage {
        let w = room.world; var all = Stage.pieces(w, hour: room.hour, cat: room.body.x, dent: empty ? 0 : room.dent, open: room.open); canvas.clear = room.open
        let mine = Set(w.things.flatMap { [$0.id, $0.id + "Back", $0.id + "Front"] } + ["sky", "room"]); if sky == nil { sky = all.filter { !mine.contains($0.id) } } // 云停在头一张的地方，不然绕回来会跳
        let still = Dictionary(uniqueKeysWithValues: sky!.map { ($0.id, $0) }); all = all.compactMap { mine.contains($0.id) ? $0 : still[$0.id] }
        if empty { all.removeAll { q in w.get(q.id).map { $0.loose || $0.look == "butterfly" } ?? false } }
        canvas.bare = empty; canvas.slip = slip; return canvas.photo(all, r, room.body.life.plan, room.body.pose, px: px) }
}
