import Foundation

/// One atomic managed value avoids combining fields from different policy sources.
public enum ManagedBrandingProfile {
    public static let domain = "com.cletechguy.noticehub"
    public static let key = "OrganizationBranding"

    public static func export(_ profile: OrganizationProfile) throws -> Data {
        var settingsOnly = profile
        settingsOnly.logoPNG = nil // Legacy logos must not propagate as notification attachments.
        let settings = try settingsOnly.encoded()
        let payload: [String: Any] = [
            "PayloadType": "com.apple.ManagedClient.preferences",
            "PayloadVersion": 1,
            "PayloadIdentifier": "com.cletechguy.noticehub.branding.preferences",
            "PayloadUUID": "61991C79-DC85-4C1D-934A-D9184877170F",
            "PayloadDisplayName": "NoticeHub Organization Settings",
            "PayloadContent": [domain: ["Forced": [["mcx_preference_settings": [key: settings]]]]]
        ]
        let configuration: [String: Any] = [
            "PayloadType": "Configuration", "PayloadVersion": 1,
            "PayloadIdentifier": "com.cletechguy.noticehub.branding",
            "PayloadUUID": "36079528-9A39-4081-AD36-91A45918451B",
            "PayloadDisplayName": "NoticeHub — \(profile.displayName)",
            "PayloadDescription": "Manages NoticeHub organization settings. The notification icon is set in the signed app build and cannot be changed by this profile.",
            "PayloadScope": "System", "PayloadContent": [payload]
        ]
        return try PropertyListSerialization.data(fromPropertyList: configuration, format: .xml, options: 0)
    }
}
