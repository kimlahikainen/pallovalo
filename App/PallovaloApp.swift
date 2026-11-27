import SwiftUI

@main
struct PallovaloApp: App {
    @StateObject private var lamp = LampController()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(lamp)
        }
    }
}
