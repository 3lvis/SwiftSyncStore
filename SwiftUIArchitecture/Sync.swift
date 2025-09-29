import Foundation
import Observation

public protocol SyncEntity: Identifiable, Equatable {
    var updatedAt: Date { get }
}

public protocol SyncService<Entity> {
    associatedtype Entity: SyncEntity & Codable
    func fetchAll() async throws -> [Entity]
    func upsert(_ entity: Entity) async throws -> Entity
    func delete(id: Entity.ID) async throws
}

public struct SyncSnapshot<E: Codable>: Codable {
    public var items: [E]
    public var lastSync: Date?
    public var schemaVersion: Int = 1
}

@Observable @MainActor
public final class SyncStore<E: SyncEntity & Codable> {
    public private(set) var items: [E] = []
    public private(set) var lastSync: Date?
    public private(set) var isBooting = false
    public private(set) var isSyncing = false

    private var inFlight = 0 {
        didSet {
            if inFlight > 0 {
                isSyncing = true
            } else {
                // Grace period to avoid flash on very short operations
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 250_000_000) // 250ms
                    if inFlight == 0 { isSyncing = false }
                }
            }
        }
    }
    private var byID: [E.ID: E] = [:]

    private let service: any SyncService<E>

    private var cache: DiskCache<SyncSnapshot<E>>?
    private let cacheLocation: DiskCache<SyncSnapshot<E>>.Location

    public init(service: some SyncService<E>,
                cacheLocation: DiskCache<SyncSnapshot<E>>.Location? = nil) {
        self.service = service
        self.cacheLocation = cacheLocation ?? .init()
    }

    private var didStart = false

    public func start(autoRefresh: Bool = true) async throws {
        if didStart { return }
        do {
            try await boot()
            if autoRefresh {
                try await refresh()
            }
            didStart = true
        } catch {
            didStart = false
            throw error
        }
    }

    public func refresh() async throws {
        begin(); defer { end() }
        let remote = try await service.fetchAll()
        applyReplacing(remote)
        lastSync = Date()
        try await cache?.save(SyncSnapshot(items: items, lastSync: lastSync))
    }

    public func upsert(_ draft: E) async throws {
        let previous = byID[draft.id]
        applyLocalUpsert(draft)
        begin(); defer { end() }
        do {
            let saved = try await service.upsert(draft)
            applyMerge([saved])
            lastSync = Date()
            try await cache?.save(SyncSnapshot(items: items, lastSync: lastSync))
        } catch {
            if let previous { applyLocalUpsert(previous) } else { applyLocalDelete(id: draft.id) }
            throw error
        }
    }

    public func delete(id: E.ID) async throws {
        let previous = byID[id]
        applyLocalDelete(id: id)
        begin(); defer { end() }
        do {
            try await service.delete(id: id)
            lastSync = Date()
            try await cache?.save(SyncSnapshot(items: items, lastSync: lastSync))
        } catch {
            if let previous { applyLocalUpsert(previous) }
            throw error
        }
    }

    private var didBoot = false

    private func boot() async throws {
        if didBoot { return }
        isBooting = true
        begin(); defer { isBooting = false; end() }

        let disk = try DiskCache<SyncSnapshot<E>>(location: cacheLocation)
        self.cache = disk

        if let snap = try await disk.load() {
            applyReplacing(snap.items)
            lastSync = snap.lastSync
        }

        didBoot = true
    }

    @inline(__always) private func begin() { inFlight += 1 }
    @inline(__always) private func end()   { inFlight -= 1 }

    private func applyReplacing(_ list: [E]) {
        byID = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        items = byID.values.sorted(by: sort)
    }
    private func applyMerge(_ list: [E]) {
        for s in list {
            if let cur = byID[s.id], cur.updatedAt >= s.updatedAt { continue }
            byID[s.id] = s
        }
        items = byID.values.sorted(by: sort)
    }
    private func applyLocalUpsert(_ entity: E) {
        byID[entity.id] = entity
        items = byID.values.sorted(by: sort)
    }
    private func applyLocalDelete(id: E.ID) {
        byID.removeValue(forKey: id)
        items = byID.values.sorted(by: sort)
    }
    private var sort: (E, E) -> Bool {
        { a, b in
            if a.updatedAt != b.updatedAt { return a.updatedAt > b.updatedAt }
            return String(describing: a.id) < String(describing: b.id)
        }
    }
}
