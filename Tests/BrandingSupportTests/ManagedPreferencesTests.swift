import XCTest
@testable import BrandingSupport
import OrganizationBranding

final class ManagedPreferencesTests: XCTestCase {
    func testUnforcedValueIsIgnoredWithoutReading() throws {
        XCTAssertNil(try ManagedPreferences.read(isForced: false) { XCTFail("Must ignore unmanaged preferences"); return Data() })
    }
    func testForcedDataAndInvalidTypes() throws {
        let data = try OrganizationProfile(name: "Managed").encoded()
        XCTAssertEqual(try ManagedPreferences.read(isForced: true) { data }, data)
        XCTAssertThrowsError(try ManagedPreferences.read(isForced: true) { "not data" })
        XCTAssertThrowsError(try ManagedPreferences.read(isForced: true) { nil })
        XCTAssertThrowsError(try ManagedPreferences.read(isForced: true) { Data(count: OrganizationProfile.maximumBytes + 1) })
    }
}

extension ManagedPreferencesTests {
    func testUnmanagedSettingsRequireAdmin() {
        XCTAssertTrue(ManagedPreferences.setupAllowed(isForced: false, value: nil, admin: true))
        XCTAssertFalse(ManagedPreferences.setupAllowed(isForced: false, value: true, admin: false))
    }
    func testForcedSettingsPolicyTakesPriority() {
        XCTAssertTrue(ManagedPreferences.setupAllowed(isForced: true, value: true, admin: false))
        XCTAssertFalse(ManagedPreferences.setupAllowed(isForced: true, value: false, admin: true))
        for value: Any? in [nil, "true", 1] {
            XCTAssertFalse(ManagedPreferences.setupAllowed(isForced: true, value: value, admin: true))
        }
    }
}
