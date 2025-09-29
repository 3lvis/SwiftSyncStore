import Foundation

public struct Item: SyncEntity, Codable, Equatable {
    public let id: String
    public var title: String
    public var updatedAt: Date

    public init(id: String = UUID().uuidString, title: String, updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.updatedAt = updatedAt
    }
}
