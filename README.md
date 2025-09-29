# SwiftSyncStore

> An experimental exploration of a simple, generic sync layer for Swift apps.
> Currently built and tested with SwiftUI, but the core concepts are **not SwiftUI-specific**.

---

## What is this?

This repo is an experiment in building a lightweight sync layer that:

* Defines a **generic `SyncEntity` protocol** for any domain model (must be `Codable`, `Equatable`, `Identifiable`).
* Provides a **`SyncService` abstraction** for remote operations (`fetchAll`, `upsert`, `delete`).
* Persists a **local cache** via `DiskCache<T: Codable>` (actor-isolated JSON storage).
* Maintains an **observable `SyncStore`** that tracks entities, syncing state, and optimistic updates.

The sample app wires these pieces together with SwiftUI views for editing and listing “Items”.

---

## Features

* **Automatic bootstrapping**: loads cached state from disk, then refreshes from the service.
* **Optimistic UI**: local updates apply immediately, and are rolled back if the network fails.
* **Disk persistence**: entities survive app restarts.
* **SwiftUI integration**: store is marked `@Observable @MainActor`, so your UI updates reactively.
* **Test service included**: `MockItemsService` simulates a backend with delay.

---

## Example usage

```swift
let service = MockItemsService(seed: [
    Item(title: "Buy milk"),
    Item(title: "Walk dog", updatedAt: Date().addingTimeInterval(-3600))
])

let store = SyncStore<Item>(service: service)

ContentView(store: store)
```

Inside a SwiftUI view:

```swift
.task {
    do { try await store.start() }
    catch { alertMessage = "Boot failed: \(error.localizedDescription)" }
}

.refreshable {
    do { try await store.refresh() }
    catch { alertMessage = "Refresh failed: \(error.localizedDescription)" }
}
```

---

## Project structure

* `Sync.swift` → Core protocols and generic `SyncStore`
* `DiskCache.swift` → Codable JSON disk persistence
* `Item.swift` → Example entity
* `ItemsService.swift` → Example service and mock backend
* `ContentView.swift` / `ItemEditor.swift` → SwiftUI demo UI
* `Main.swift` → App entry point

---

## Status

🚧 **Exploration stage** — API is not stable, and this is not published as a package.
If it matures, the sync core could be split into a separate package with SwiftUI/UIKit bindings as optional layers.
