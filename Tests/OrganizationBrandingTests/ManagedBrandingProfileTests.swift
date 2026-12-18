import XCTest
@testable import OrganizationBranding

final class ManagedBrandingProfileTests: XCTestCase {
    func testExportHasSystemForcedPreferencesAndStableIdentity() throws {
        let profile = OrganizationProfile(name: "Example & Company", supportEmail: "help@example.test")
        let data = try ManagedBrandingProfile.export(profile)
        let root = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        XCTAssertEqual(root["PayloadType"] as? String, "Configuration")
        XCTAssertEqual(root["PayloadScope"] as? String, "System")
        let payload = try XCTUnwrap((root["PayloadContent"] as? [[String: Any]])?.first)
        XCTAssertEqual(payload["PayloadType"] as? String, "com.apple.ManagedClient.preferences")
        let content = try XCTUnwrap(payload["PayloadContent"] as? [String: Any])
        let domain = try XCTUnwrap(content[ManagedBrandingProfile.domain] as? [String: Any])
        let forced = try XCTUnwrap((domain["Forced"] as? [[String: Any]])?.first)
        let settings = try XCTUnwrap(forced["mcx_preference_settings"] as? [String: Any])
        let embedded = try XCTUnwrap(settings[ManagedBrandingProfile.key] as? Data)
        XCTAssertEqual(try OrganizationProfile.decode(embedded), profile)
        XCTAssertNotNil(UUID(uuidString: try XCTUnwrap(root["PayloadUUID"] as? String)))
        XCTAssertEqual(data, try ManagedBrandingProfile.export(profile))
        try data.write(to: URL(fileURLWithPath: "/tmp/noticehub-example.mobileconfig"))
    }
    func testMDMExportDropsLegacyLogo() throws {
        let profile = OrganizationProfile(name: "Example", logoPNG: Data([1, 2, 3]))
        let data = try ManagedBrandingProfile.export(profile)
        let xml = try XCTUnwrap(String(data: data, encoding: .utf8))
        let root = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let payload = try XCTUnwrap((root["PayloadContent"] as? [[String: Any]])?.first)
        let domains = try XCTUnwrap(payload["PayloadContent"] as? [String: Any])
        let domain = try XCTUnwrap(domains[ManagedBrandingProfile.domain] as? [String: Any])
        let forced = try XCTUnwrap((domain["Forced"] as? [[String: Any]])?.first)
        let settings = try XCTUnwrap(forced["mcx_preference_settings"] as? [String: Any])
        let exported = try OrganizationProfile.decode(XCTUnwrap(settings[ManagedBrandingProfile.key] as? Data))
        XCTAssertNil(exported.logoPNG)
        XCTAssertEqual(exported.name, profile.name)
        XCTAssertTrue(xml.contains("Configuration"))
    }
    func testExportRejectsInvalidSettings() {
        XCTAssertThrowsError(try ManagedBrandingProfile.export(OrganizationProfile(accentHex: "bad")))
    }
}
