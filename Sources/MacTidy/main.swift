import SwiftUI

@main
struct MacTidyApp: App {
    init() {
        if CLI.shouldRun() { CLI.run() }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 980, minHeight: 660)
        }
        .windowStyle(.hiddenTitleBar)
    }
}
