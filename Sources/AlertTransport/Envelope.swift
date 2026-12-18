import Foundation
import AlertCore

/// Transport metadata is separate from the platform-independent alert schema.
public struct Envelope: Codable {
    public static let maximumBytes = 16000
    public static let lifetime: TimeInterval = 300
    public let version: Int
    public let requestID: UUID
    public let sequence: UInt64
    public let userID: UInt32
    public let createdAt: Date
    public let expiresAt: Date
    public let command: Command

    public init(sequence: UInt64, userID: UInt32, command: Command, now: Date = Date()) {
        version = 1; requestID = UUID(); self.sequence = sequence; self.userID = userID
        createdAt = now; expiresAt = now.addingTimeInterval(Self.lifetime); self.command = command
    }
    public func validate(userID: UInt32, now: Date = Date()) throws {
        guard version == 1, sequence > 0, self.userID == userID, userID >= 500,
              createdAt.timeIntervalSince1970.isFinite, expiresAt.timeIntervalSince1970.isFinite,
              createdAt <= now.addingTimeInterval(5), expiresAt > now,
              expiresAt > createdAt, expiresAt.timeIntervalSince(createdAt) <= Self.lifetime else {
            throw InputError.invalid
        }
        _ = try command.encoded()
    }
    public func encoded() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count <= Self.maximumBytes else { throw InputError.invalid }
        return data
    }
    public static func decode(_ data: Data) throws -> Envelope {
        guard data.count <= maximumBytes else { throw InputError.invalid }
        return try JSONDecoder().decode(Self.self, from: data)
    }
}
