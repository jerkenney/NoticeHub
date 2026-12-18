# NoticeHub 0.4.9 Graphite (build 20)

This is the first independent release candidate for NoticeHub, a native macOS app for notices sent by an administrator or device-management service. NoticeHub is MIT-licensed and runs locally without a NoticeHub account or server.

Build 20 replaces the four decorative restart and Signal illustrations with project-original artwork. The app icon, bundle identity, and runtime behavior remain unchanged. See [Artwork provenance](Artwork-Provenance.md).

## What’s included

- Native notifications with a route to the matching notice, and a Graphite inbox in light and dark appearances.
- A local history that distinguishes unread, acknowledged, and resolved notices.
- Optional Root3 SupportApp integration for an IT Alerts tile and unread badge. NoticeHub does not add a separate persistent menu bar item.
- Read-only Addigy app-update summaries in one rolling notice. The scheduled checks are at 9 a.m. and 1 p.m. local time, with at most one reminder per day. Opening the inbox refreshes the summary without posting a banner.
- Organization branding, managed access to administrative Settings, and reusable MDM scripts.

## Install and verify

Requires macOS 13 or later. The Developer ID-signed, notarized package contains both Apple silicon and Intel slices. After downloading it, verify the checksum and Gatekeeper assessment before installing. Run these commands from the directory containing both release files:

```sh
shasum -a 256 -c SHA256SUMS.txt
pkgutil --check-signature NoticeHub-0.4.9-build20-Graphite.pkg
xcrun stapler validate NoticeHub-0.4.9-build20-Graphite.pkg
spctl --assess --type install --verbose=2 NoticeHub-0.4.9-build20-Graphite.pkg
```

The build 20 installer’s SHA-256 is `206b1063a58f2a1dfe60befa76437bf513efae22534d71382875b9dfce98adc7`. Apple notarization accepted this package, and its ticket is stapled. Do not reuse an earlier package or checksum.

The independent bundle ID is `com.cletechguy.noticehub`. This package is not an in-place upgrade for a differently identified or signed distribution. Follow the [installation and rollback guide](wiki/Installation.md) and pilot in an isolated environment before assigning through MDM.

## Verification and limitations

The signed build 20 was installed and checked in an isolated Apple silicon guest. Restart and managed-update illustrations rendered in light and dark modes. The test covered header alignment, separation from notice text, readability, wide-window sizing, and fallback to the restart symbol at compact width. See the [build 20 captures](screenshots/README.md).

Build 19 established the broader functional baseline below.

- On an Apple silicon macOS 26.5 guest, clean installation, native notification delivery, and direct cold launch passed. The NoticeHub application menu responded on the first click after the cold launch.
- With Root3 SupportApp 3.0.5 and isolated test configuration, the unread badge appeared without opening the popover and cleared after the last notice was read. Its IT Alerts item opened the NoticeHub inbox.
- Managed Settings passed local admin and standard-user checks: default access differed by role, forced Boolean `false` blocked access, and forced Boolean `true` enabled the standard-user shortcut.
- Reinstalling the exact signed build 19 preserved history, acknowledgments, and branding byte-for-byte. A fresh native banner arrived after reinstall without changing notification permissions.
- The reviewed uninstaller removed the app, helper, queue, launch jobs, Root3 status script, and NoticeHub package receipts. It retained history, acknowledgments, branding, unrelated files and scripts, shared-directory metadata, and the installed SupportApp app and profiles.
- Intel is included in the universal installer, but Intel runtime testing remains outstanding. Build 19 had no older signed independent installer. Verify the signed build 19 → build 20 upgrade separately; reinstalling the same build did not test migration.
- Addigy update checks, reminder logic and resolution passed isolated fixtures. Live Addigy pending-update validation remains outstanding. NoticeHub can open Addigy Self Service, but does not install apps itself.
- Notification display is subject to macOS notification permissions and Focus. Acknowledgment is local, not a remote delivery or compliance report.
- Restart actions beyond acknowledgment, additional predefined MDM actions, and mobile clients are not included.

[Documentation](wiki/Home.md) · [Changelog](../CHANGELOG.md) · [License](../LICENSE) · [Artwork provenance](Artwork-Provenance.md)
