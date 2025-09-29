import Foundation

public protocol ItemsService: SyncService where Entity == Item {
    func fetchItems() async throws -> [Item]
    func upsert(_ item: Item) async throws -> Item
    func delete(id: String) async throws
}

extension ItemsService {
    public func fetchAll() async throws -> [Item] { try await fetchItems() }
}

public final class MockItemsService: ItemsService {
    private var storage: [String: Item] = [:]
    private let delay: TimeInterval

    public init(seed: [Item] = [], delay: TimeInterval = 0.8) {
        for s in seed { storage[s.id] = s }
        self.delay = delay
    }

    public func fetchItems() async throws -> [Item] {
        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        return storage.values.sorted { $0.updatedAt > $1.updatedAt }
    }

    public func upsert(_ item: Item) async throws -> Item {
        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        var copy = item
        copy.updatedAt = Date()
        storage[copy.id] = copy
        return copy
    }

    public func delete(id: String) async throws {
        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        storage.removeValue(forKey: id)
    }
}
