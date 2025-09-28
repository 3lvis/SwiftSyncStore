import Foundation

public actor DiskCache<T: Codable> {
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
        let url = self.url
        
        let maybeData = try await Task.detached { () -> Data? in
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            return try Data(contentsOf: url)
        }.value
        
        guard let data = maybeData else { return nil }
        return try decoder.decode(T.self, from: data)
    }
    
    public func save(_ value: T) async throws {
        let data = try encoder.encode(value)
        let url = self.url
        
        try await Task.detached { () -> Void in
            try data.write(to: url, options: .atomic)
        }.value
    }
}
