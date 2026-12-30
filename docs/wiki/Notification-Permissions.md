# Notification permissions

Use the [NoticeHub Notifications profile](../examples/noticehub-notifications.mobileconfig) with independent build 20 or build 22 (`com.cletechguy.noticehub`). It uses [Apple's Notifications payload](https://developer.apple.com/documentation/devicemanagement/notifications), not PPPC or direct Notification Center database changes. The bundle ID must match the installed distribution. The administrative Settings profile does not grant notification permission.

| Apple macOS key | Example value | Effect |
| --- | --- | --- |
| `NotificationsEnabled` | `true` | Allow notifications for NoticeHub. |
| `AlertType` | `1` | Temporary banner; `0` means none and `2` means persistent. |
| `ShowInNotificationCenter` | `true` | Keep notices in Notification Center according to macOS behavior. |
| `SoundsEnabled` | `true` | Allow notification sounds where the app requests one. |
| `BadgesEnabled` | `true` | Allow the application icon badge; independent of the optional SupportApp badge. |
| `ShowInLockScreen` | `false` | Hide on Lock Screen by default. Change only after assessing the sensitivity of notice text. |

Apple's [published schema](https://github.com/apple/device-management/blob/release/mdm/profiles/com.apple.notificationsettings.yaml) marks `PreviewType` unsupported on macOS. Set the preview policy in **System Settings → Notifications** where applicable; don't add the iOS-only key to this profile. Keep confidential content out of native notifications and confirm your site's lock-screen and preview behavior.

## Test before the first managed notice

1. Use a disposable macOS VM or clean test user with no existing NoticeHub notification state. Keep the screen unlocked and verify Focus isn't suppressing banners.
2. Deliver the Notifications profile via the device channel and verify installation before sending notices. For an isolated local test only, macOS also supports manual installation of this payload via System Settings; MDM transport still needs a separate scoped check.
3. Install the [approved signed package](Installation.md). Do not open NoticeHub manually or accept a notification permission prompt before the test. A background launch by the installed agent is expected.
4. From a signed-in standard user's session, submit a new test notice through a root-run job. Observe the banner directly, record whether any permission prompt appeared and confirm View Details opens the matching notice. Repeat with a separate clean account or VM snapshot without the profile as a control.
5. Record profile delivery, queue result and observed banner result separately. Exit 0 means the notice was queued, not that macOS displayed a banner. If the profile isn't effective, check its scope and bundle ID, Notifications and Focus settings, and the signed-in session before retrying.

Without MDM, open NoticeHub and allow notifications in the macOS prompt or System Settings, then send a test notice. See [Addigy and Jamf deployment](MDM-Deployment.md) and [CLI troubleshooting](CLI.md).
