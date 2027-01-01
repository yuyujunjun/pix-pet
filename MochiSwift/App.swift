import SwiftUI
import UserNotifications

@main struct PixApp:App {
    init() {UNUserNotificationCenter.current().delegate=Door.shared} // 点通知打开 App 时，要赶在起来之前接上
    var body:some Scene {WindowGroup {Room()}}
}
