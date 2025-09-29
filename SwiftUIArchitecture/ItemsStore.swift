import Foundation
import Observation

@Observable @MainActor
public final class ItemsStore {
    public private(set) var items: [Item] = []
    public private(set) var lastSync: Date?
    public private(set) var isBooting: Bool = false
    public private(set) var isSyncing: Bool = false

    private var inFlight = 0 { didSet { isSyncing = inFlight > 0 } }
    @inline(__always) private func begin() { inFlight += 1 }
    @inline(__always) private func end()   { inFlight -= 1 }

    private var byID: [String: Item] = [:]
    private let service: ItemsService
    private let cacheLocation: DiskCache<Snapshot>.Location
    private var cache: DiskCache<Snapshot>?

    public struct Snapshot: Codable, Sendable {
        public var items: [Item]
        public var lastSync: Date?
        public var schemaVersion: Int = 1
    }

    public init(service: ItemsService, cacheLocation: DiskCache<Snapshot>.Location? = nil) {
        self.service = service
        self.cacheLocation = cacheLocation ?? DiskCache<Snapshot>.Location()
    }

    public func start() async throws { try await boot() }

    public func refresh() async throws {
        begin(); defer { end() }
        let remote = try await service.fetchItems()
        applyReplacing(remote)
        lastSync = Date()
        try await cache?.save(Snapshot(items: items, lastSync: lastSync))
    }

    public func upsert(_ draft: Item) async throws {
        let previous = byID[draft.id]
        applyLocalUpsert(draft)
        begin(); defer { end() }
        do {
            let saved = try await service.upsert(draft)
            applyMerge([saved])
            lastSync = Date()
            try await cache?.save(Snapshot(items: items, lastSync: lastSync))
        } catch {
            if let previous { applyLocalUpsert(previous) } else { applyLocalDelete(id: draft.id) }
            throw error
        }
    }

    public func delete(id: String) async throws {
        let previous = byID[id]
        applyLocalDelete(id: id)
        begin(); defer { end() }
        do {
            try await service.delete(id: id)
            lastSync = Date()
            try await cache?.save(Snapshot(items: items, lastSync: lastSync))
        } catch {
            if let previous { applyLocalUpsert(previous) }
            throw error
        }
    }

    private var didBoot = false
    private func boot() async throws {
        guard !didBoot else { return }
        didBoot = true
        isBooting = true
        begin(); defer { isBooting = false; end() }
        let disk = try DiskCache<Snapshot>(location: cacheLocation)
        self.cache = disk
        if let snap = try await disk.load() { applyReplacing(snap.items); lastSync = snap.lastSync }
        try await refresh()
    }

    private func applyReplacing(_ list: [Item]) {
        byID = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        items = byID.values.sorted(by: sort)
    }

    private func applyMerge(_ list: [Item]) {
        for s in list {
            if let cur = byID[s.id], cur.updatedAt >= s.updatedAt { continue }
            byID[s.id] = s
        }
        items = byID.values.sorted(by: sort)
    }

    private func applyLocalUpsert(_ item: Item) {
        byID[item.id] = item
        items = byID.values.sorted(by: sort)
    }

    private func applyLocalDelete(id: String) {
        byID.removeValue(forKey: id)
        items = byID.values.sorted(by: sort)
    }

    private var sort: (Item, Item) -> Bool {
        { a, b in
            if a.updatedAt != b.updatedAt { return a.updatedAt > b.updatedAt }
            return a.id < b.id
        }
    }
}
