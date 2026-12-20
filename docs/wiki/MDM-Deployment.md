# Addigy and Jamf deployment

Pilot on one approved, signed-in test Mac. For the internal 0.5.0 build 22, use the versioned 0.5.0 templates only after the installer is verified on the target. Keep build 20 on the original templates until both the application and helper are upgraded. Review privacy settings in the [Notifications profile](../examples/noticehub-notifications.mobileconfig); install and verify it **before sending the first managed notice**. [Notification permissions](Notification-Permissions.md) explains how to test first-notice delivery without opening the app manually. Use the [administrative Settings profile](../examples/noticehub-admin-settings.mobileconfig) separately if needed; it controls the Settings menu, not banner authorization.

## Addigy

1. Upload the signed installer as Smart Software using a tester-only policy. [Verify its checksum and signature](Installation.md) before uploading.
2. Upload the Notifications `.mobileconfig` as a custom configuration profile in the MDM catalog, assign it to the approved tester scope, and confirm device delivery. Do not assume that installing the PKG or assigning both items guarantees delivery order.
3. Add a [template](Notification-Templates.md) as a Custom Script, review its variables, and run it only on the tester after the profile and package are present. Confirm exit status separately from banner delivery and the resulting NoticeHub history item.

For routine notices, edit the three content fields and leave the ID blank.
Run the Saved Script on demand or once. The per-device execution log shows
the generated ID. If a recurring job is required, gate it on a state change
and reuse a configured ID for that event; a blank ID creates a new notice on
every run.

[Addigy Smart Software PKG guide](https://support.addigy.com/hc/en-us/articles/4405448153235-How-To-Create-Smart-Software-Items-pkg-files) · [Custom profiles](https://support.addigy.com/hc/en-us/articles/4403542439315-How-to-Configure-and-Deploy-a-Custom-Profile) · [Saved scripts](https://support.addigy.com/hc/en-us/articles/4403542256275-Creating-and-Running-Scripts-on-Your-Devices-Saved-Scripts)

## Jamf Pro

1. Upload the signed installer in **Packages** and add it to a scoped pilot policy.
2. In **Computers → Configuration Profiles**, upload the Notifications profile or reproduce its keys with the native Notifications payload. Use computer-level scope on the test Mac and verify the profile installed before scheduling the first delivery script.
3. Upload a [template](Notification-Templates.md) under **Scripts** and attach it to a pilot policy. Edit the script constants; the script does not map Jamf positional parameters to its configuration. Confirm the policy result and have the console user verify the banner and notice history.

Use a manual trigger or a suitable once-per-computer policy for routine
notices with automatic IDs. Do not attach a blank-ID script to a recurring
check-in unless a new notice at each execution is intentional. Use a shared
explicit ID for a managed campaign you expect to amend or remove. The Jamf
policy log records the final ID and queue result, not banner delivery.

[Jamf Pro policy payload reference](https://learn.jamf.com/r/en-US/jamf-pro-documentation-current/Policy_Payload_Reference)

## Optional SupportApp integration

Use the [SupportApp example](../examples/noticehub-supportapp-example.plist) to merge the tile and notifier setting into the existing device-scoped profile. Do not replace all of its Rows or unrelated preferences. See [SupportApp and its unread badge](SupportApp.md). When staging management scripts on disk, use `/Library/Management/Scripts` and preserve unrelated files. Never run the NoticeHub GUI as root.

See [Addigy managed updates](Managed-Updates.md) and [installation and rollback](Installation.md). Do not broaden the pilot based on a successful queue result alone.
