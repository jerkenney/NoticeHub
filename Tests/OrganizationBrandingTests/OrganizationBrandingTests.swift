import XCTest
@testable import OrganizationBranding

final class OrganizationBrandingTests: XCTestCase {
    func testRoundTripAndNeutralDefault() throws {
        XCTAssertEqual(OrganizationProfile().displayName, "NoticeHub")
        let profile = OrganizationProfile(name: "Example Company", accentHex: "#AA22ff", supportEmail: "help@example.com", supportPhone: "555-1234")
        XCTAssertEqual(try OrganizationProfile.decode(profile.encoded()), profile)
    }
    func testRejectsUnsupportedVersion() throws {
        var profile = OrganizationProfile(); profile.version = 2
        XCTAssertThrowsError(try OrganizationProfile.decode(JSONEncoder().encode(profile)))
    }
    func testRejectsInvalidColorsAndText() {
        for color in ["blue", "#123", "#GGGGGG", "#12345678"] {
            XCTAssertThrowsError(try OrganizationProfile(accentHex: color).validate())
        }
        for name in ["Company\nFake sender", "Company\0", String(repeating: "a", count: 161)] {
            XCTAssertThrowsError(try OrganizationProfile(name: name).validate())
        }
        XCTAssertThrowsError(try OrganizationProfile(supportEmail: String(repeating: "x", count: 255)).validate())
        XCTAssertThrowsError(try OrganizationProfile(supportPhone: "Call\rNow").validate())
    }
    func testRejectsOversizedAndEmptyLogo() {
        XCTAssertThrowsError(try OrganizationProfile(logoPNG: Data()).validate())
        XCTAssertThrowsError(try OrganizationProfile(logoPNG: Data(repeating: 0, count: OrganizationProfile.maximumLogoBytes + 1)).validate())
        XCTAssertThrowsError(try OrganizationProfile.decode(Data(repeating: 0, count: OrganizationProfile.maximumBytes + 1)))
    }
    func testLogoRoundTripKeepsBytes() throws {
        let profile = OrganizationProfile(logoPNG: Data([1, 2, 3]))
        // Image decoding belongs to the macOS adapter; the portable model bounds bytes.
        XCTAssertEqual(try OrganizationProfile.decode(profile.encoded()).logoPNG, profile.logoPNG)
    }
}

extension OrganizationBrandingTests {
    func testInboxSender() {
        XCTAssertNil(OrganizationProfile().inboxSender)
        XCTAssertNil(OrganizationProfile(name: "   ").inboxSender)
        XCTAssertEqual(OrganizationProfile(name: " Example IT ").inboxSender, "Example IT")
    }
}

extension OrganizationBrandingTests {
    func testLegacyMenuBarIconIsIgnoredAndNotExported() throws {
        for icon in ["tray", "not-allowed"] {
            let legacy = Data(#"""
            {"version":1,"name":"Old branding","accentHex":"#abcd00","supportEmail":"","supportPhone":"","menuBarIcon":"\#(icon)"}
            """#.utf8)
            let profile = try OrganizationProfile.decode(legacy)
            XCTAssertEqual(profile.name, "Old branding")
            XCTAssertEqual(profile.accentHex, "#abcd00")
            let exported = try XCTUnwrap(JSONSerialization.jsonObject(with: profile.encoded()) as? [String: Any])
            XCTAssertNil(exported["menuBarIcon"])
        }
    }
}
