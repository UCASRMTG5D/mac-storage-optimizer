import SwiftUI

@main
struct MacTidyApp: App {
    init() {
        if CLI.shouldRun() { CLI.run() }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 1040, minHeight: 700)
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
