/// 动作表给外面看的样子：调试面板靠它列按钮
public struct Card { public let id, name: String, needs, target: String?, from: [String], lip, over: Bool, sec: Double }
public let CARDS: [Card] = ACTION_NAMES.map { let a = ACTIONS[$0]!; return Card(id: $0, name: a.name, needs: a.needs, target: a.target, from: a.from ?? [], lip: a.lip, over: a.over, sec: a.long) }
