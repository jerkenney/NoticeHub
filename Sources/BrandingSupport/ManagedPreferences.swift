import Foundation
import CoreFoundation
import OrganizationBranding

public enum ManagedPreferences {
    public static func allowsNotificationSetup() -> Bool {
        let domain = ManagedBrandingProfile.domain as CFString
        let key = "ShowNotificationSetup" as CFString
        CFPreferencesAppSynchronize(domain)
        return setupAllowed(isForced: CFPreferencesAppValueIsForced(key, domain),
                            value: CFPreferencesCopyAppValue(key, domain),
                            admin: isAdministrator())
    }

    static func setupAllowed(isForced: Bool, value: Any?, admin: @autoclosure () -> Bool) -> Bool {
        guard isForced else { return admin() }
        guard let value, CFGetTypeID(value as CFTypeRef) == CFBooleanGetTypeID() else { return false }
        return (value as? Bool) == true
    }

    // macOS assigns GID 80 to the local admin group. Check the signed-in session.
    private static func isAdministrator() -> Bool {
        let count = getgroups(0, nil)
        guard count > 0 else { return false }
        var groups = [gid_t](repeating: 0, count: Int(count))
        let read = getgroups(count, &groups)
        return read > 0 && groups.prefix(Int(read)).contains(80)
    }

    public static func brandingData() throws -> Data? {
        let domain = ManagedBrandingProfile.domain as CFString
        let key = ManagedBrandingProfile.key as CFString
        CFPreferencesAppSynchronize(domain)
        return try read(isForced: CFPreferencesAppValueIsForced(key, domain),
                        value: { CFPreferencesCopyAppValue(key, domain) })
    }

    static func read(isForced: Bool, value: () -> Any?) throws -> Data? {
        guard isForced else { return nil }
        guard let data = value() as? Data, data.count <= OrganizationProfile.maximumBytes else {
            throw ProfileError.invalid
        }
        return data
    }
}
