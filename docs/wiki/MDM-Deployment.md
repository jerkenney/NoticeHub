# Addigy and Jamf deployment

1. [Verify the signed installer](Installation.md), then add the PKG to your Addigy software deployment or Jamf Pro Packages. Scope the install policy to the approved tester first.
2. Import the [NoticeHub administrative Settings example](../examples/noticehub-admin-settings.mobileconfig) as a device custom profile. If using SupportApp, [merge only the required tile and notifier setting](SupportApp.md) into its existing profile. Do not replace the entire Rows array.
3. Publish the reviewed `mdm-notice-template.sh` as an Addigy Custom Script or Jamf Pro policy script. Edit constants in the file; Jamf positional parameters are not automatically mapped. Both MDM methods should run it as root; never run the GUI as root. When placing scripts on disk, use `/Library/Management/Scripts`, not the helper directory, and preserve unrelated settings/files.
4. Verify behavior under a normal signed-in console session with banners enabled. Collect job exit status and user-visible outcomes separately. Start at a safe test scope; do not broaden based on a successful queue result alone.

See [CLI and templates](CLI.md), [Addigy managed updates](Managed-Updates.md), and [rollback](Installation.md).
