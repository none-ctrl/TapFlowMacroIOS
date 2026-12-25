import SwiftUI

@main
struct TapFlowMacroApp: App {
    @StateObject private var store = MacroStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
