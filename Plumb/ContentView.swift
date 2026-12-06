import SwiftUI

struct ContentView: View {
    var body: some View {
        ContentUnavailableView(
            "Plumb",
            systemImage: "ruler",
            description: Text("Room scanning is coming soon.")
        )
    }
}

#Preview {
    ContentView()
}
