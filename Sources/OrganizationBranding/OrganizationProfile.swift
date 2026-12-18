import Foundation

public struct OrganizationProfile: Codable, Equatable {
    public static let maximumLogoBytes = 300_000
    public static let maximumBytes = 450_000
    public var version: Int = 1
    public var name: String
    public var accentHex: String
    public var supportEmail: String
    public var supportPhone: String
    public var logoPNG: Data?
    // Older v1 profiles may contain menuBarIcon. Codable ignores that
    // retired key; the rest of the profile retains the same schema.
    public init(name: String = "", accentHex: String = "#2474D2", supportEmail: String = "", supportPhone: String = "", logoPNG: Data? = nil) {
        self.name = name; self.accentHex = accentHex; self.supportEmail = supportEmail
        self.supportPhone = supportPhone; self.logoPNG = logoPNG
    }
    public var inboxSender: String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
    public var displayName: String { name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "NoticeHub" : name }
    public func validate() throws {
        func validText(_ text: String, max: Int) -> Bool {
            text.utf8.count <= max && !text.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
        }
        guard version == 1, validText(name, max: 160), validText(supportEmail, max: 254),
              validText(supportPhone, max: 80), accentHex.count == 7, accentHex.first == "#",
              accentHex.dropFirst().allSatisfy({ $0.isASCII && $0.isHexDigit }),
              logoPNG == nil || (logoPNG!.count > 0 && logoPNG!.count <= Self.maximumLogoBytes) else {
            throw ProfileError.invalid
        }
    }
    public func encoded() throws -> Data {
        try validate()
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        let data = try encoder.encode(self)
        guard data.count <= Self.maximumBytes else { throw ProfileError.invalid }
        return data
    }
    public static func decode(_ data: Data) throws -> Self {
        guard data.count <= maximumBytes else { throw ProfileError.invalid }
        let profile = try JSONDecoder().decode(Self.self, from: data)
        try profile.validate(); return profile
    }
}
public enum ProfileError: Error { case invalid }
