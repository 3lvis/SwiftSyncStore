import SwiftUI

@main
struct Main: App {
    var body: some Scene {
        let service = MockItemsService(seed: [
            Item(title: "Buy milk"),
            Item(title: "Walk dog", updatedAt: Date().addingTimeInterval(-3600))
        ])
        let store = SyncStore<Item>(service: service)

        WindowGroup {
            ContentView(store: store)
        }
    }
}
