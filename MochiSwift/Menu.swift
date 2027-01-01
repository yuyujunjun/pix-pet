import Foundation

/// 一道菜。菜谱在 Menu.json，menu.py 从两份研究笔记整理出来
struct Dish:Codable,Hashable {
    /// 一样食材：包装上的英文，没有时换什么。tamimi：只在 Tamimi 的网站上看到；home：调料这类家里常备的
    struct Item:Codable,Hashable {let name:String, much:String, en:String, swap:String?, tamimi:Bool, home:Bool}
    let name:String, time:String, items:[Item], steps:[String]
}
enum Menu {
    static let all:[Dish]=Bundle.main.url(forResource:"Menu",withExtension:"json").flatMap {try? Data(contentsOf:$0)}.flatMap {try? JSONDecoder().decode([Dish].self,from:$0)} ?? []
}
