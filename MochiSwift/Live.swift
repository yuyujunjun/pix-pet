import ActivityKit
import Foundation

/// 他过来待一阵，会变的只有他什么样。since 只用来让尾巴摆起来，不显示
struct Stay:ActivityAttributes {typealias ContentState=Look;let since:Date}
/// 到点叫你的卡片。哪件事、几点的、点开去哪间
struct Card:ActivityAttributes {typealias ContentState=Look;let id:String, at:Date, opens:String?}
