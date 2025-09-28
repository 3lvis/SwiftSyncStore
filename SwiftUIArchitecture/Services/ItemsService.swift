import Foundation

public protocol ItemsService {
    func fetchItems() async throws -> [Item]
    func upsert(_ item: Item) async throws -> Item
    func delete(id: String) async throws
}
