import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            MacroBrowserView()
                .tabItem {
                    Label("Trình duyệt", systemImage: "globe")
                }

            MacroLibraryView()
                .tabItem {
                    Label("Thư viện", systemImage: "square.stack.3d.up.fill")
                }

            SwitchControlGuideView()
                .tabItem {
                    Label("Công thức iOS", systemImage: "hand.point.up.left.fill")
                }

            CPSTestView()
                .tabItem {
                    Label("Test CPS", systemImage: "gauge.with.dots.needle.67percent")
                }
        }
    }
}
