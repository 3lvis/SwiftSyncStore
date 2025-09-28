import Foundation

public actor DiskCache<T: Codable & Sendable> {
    public struct Location {
        public let directory: FileManager.SearchPathDirectory
        public let domain: FileManager.SearchPathDomainMask
        public init(directory: FileManager.SearchPathDirectory = .cachesDirectory,
                    domain: FileManager.SearchPathDomainMask = .userDomainMask) {
            self.directory = directory
            self.domain = domain
        }
    }
    
    private let url: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    
    public init(location: Location = .init()) throws {
        let dir = try FileManager.default.url(for: location.directory,
                                              in: location.domain,
                                              appropriateFor: nil,
                                              create: true)
        let base = String(describing: T.self).replacingOccurrences(of: ".", with: "_").lowercased()
        self.url = dir.appendingPathComponent(base).appendingPathExtension("json")
        encoder = JSONEncoder()
        decoder = JSONDecoder()
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }
    
    public func load() async throws -> T? {
        try await Task.detached { [url = self.url, decoder = self.decoder] in
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            let data = try Data(contentsOf: url)
            return try decoder.decode(T.self, from: data)
        }.value
    }
    
    public func save(_ value: T) async throws {
        try await Task.detached { [url = self.url, encoder = self.encoder] in
            let data = try encoder.encode(value)
            try data.write(to: url, options: .atomic)
        }.value
    }
}
