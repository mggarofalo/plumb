import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label("Plumb", systemImage: "ruler")
            } description: {
                Text("Room scanning is coming soon.")
            } actions: {
                #if DEBUG
                NavigationLink("Accuracy Spike") { SpikeScreen() }
                #endif
            }
        }
    }
}

#Preview {
    ContentView()
}
