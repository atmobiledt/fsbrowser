import SwiftUI

@main
struct ATAppGroupExplorerApp: App {
    var body: some Scene {
        WindowGroup {
            GroupAccessView()
                .preferredColorScheme(.dark)
        }
    }
}
