# NoticeHub

NoticeHub delivers local IT notices to Mac users and provides a Graphite inbox with history. Open the app from Applications, use **IT Alerts** if you configured Root3 SupportApp, or click a native notification to view the matching notice. SupportApp, if configured, is the only persistent menu bar entry for the integration.

This guide describes the independent NoticeHub **0.4.9 Graphite** distribution. The default app bundle is `/Applications/NoticeHub.app`, bundle ID `com.cletechguy.noticehub`, with internal executable `noticehub-app`. Its helper is `noticehub-cli`. Commands use the default package identity; custom builds must use their generated paths and preference domains. It requires macOS 13 or later and a package matching the device architecture. Use SupportApp 3.0.4 or later when enabling that integration. Scoped installation and production release require approval.

**Validation scope:** Isolated SQLite fixture coverage is not a substitute for live Addigy pending-update testing. Confirm signed installation and integration behavior on your test Mac before assigning any production policies.

[View the build 20 Graphite inbox in both appearances and the full screenshot gallery](../screenshots/README.md).

![NoticeHub’s dark Graphite inbox showing fictional pending updates](../screenshots/graphite-dark.png)

## Documentation

- [Overview and architecture](Architecture.md)
- [Distribution identities and isolated review builds](Distribution-Identity.md)
- [Installation, upgrades and removal](Installation.md)
- [Source build, signing and notarization](Building.md)
- [Branding, Settings and managed preferences](Administration.md)
- [Addigy and Jamf deployment](MDM-Deployment.md)
- [Root3 SupportApp and automatic unread badge](SupportApp.md)
- [Addigy managed application updates](Managed-Updates.md)
- [Notification permissions](Notification-Permissions.md)
- [Notification templates](Notification-Templates.md)
- [CLI reference](CLI.md)
- [Troubleshooting and diagnostics](Troubleshooting.md)
- [Limitations and future development](Limitations.md)
- [Maintain this documentation](PUBLISHING.md)
