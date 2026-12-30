<p align="center">
  <img src="Resources/NoticeHub-icon.png" alt="NoticeHub icon" width="120">
</p>

<h1 align="center">NoticeHub</h1>

<p align="center"><strong>Native IT notices for managed Macs.</strong></p>

<p align="center">Send a macOS notification from your management platform. Give people an inbox where they can find it again.</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="https://github.com/jerkenney/NoticeHub/wiki">Wiki</a> ·
  <a href="CONTRIBUTING.md">Contributing</a>
</p>

NoticeHub is an independent, open-source macOS app. It runs on the Mac with no NoticeHub server or account. You decide who can send notices through your existing management tools.

| Graphite dark | Graphite light |
| --- | --- |
| ![Dark NoticeHub inbox showing pending software updates](docs/screenshots/graphite-dark.png) | ![Light NoticeHub inbox showing pending software updates](docs/screenshots/graphite-light.png) |

Captured from build 20 with fictional notices and fixture update data. [See all screenshots, including restart notices and Settings](docs/screenshots/README.md).

![NoticeHub scheduled maintenance notice shown as a native macOS notification](docs/screenshots/native-notification.png)

A fictional scheduled-maintenance notice shown through native macOS notifications.

![Orange unread badge on the Root3 SupportApp menu bar icon](docs/screenshots/root3-unread-badge.png)

The optional Root3 SupportApp badge is shown here with a fictional unread notice. [Set up SupportApp integration](docs/wiki/SupportApp.md).

| What it does | What people see |
| --- | --- |
| **Native macOS notifications** | An IT message in Notification Center, with an action that can take them to the full notice. macOS permission and Focus still apply. |
| **Notice history and unread indicators** | A Graphite inbox with read, acknowledged and resolved states. Dismissing a banner does not erase its notice. |
| **MDM delivery** | Send, replace or remove a notice using a root-run script with Addigy, Jamf Pro or another macOS management tool. |
| **Organization branding** | Set an inbox logo and company name. Build a signed variant to change the app name or the native notification icon. |
| **Optional Root3 SupportApp integration** | An IT Alerts tile and a menu bar badge that can update without opening the SupportApp popover. |
| **Addigy managed app updates** | A read-only list of pending apps in one rolling notice, with at most one reminder per day and a link to Self Service. |

## Install

Download the signed, notarized universal installer and checksum from the [NoticeHub 0.4.9 Graphite public beta](https://github.com/jerkenney/NoticeHub/releases/tag/v0.4.9-beta).

Follow the [installation and rollback guide](docs/wiki/Installation.md) and pilot on one approved Mac before assigning through MDM. From the directory containing the downloaded installer and checksum:

```sh
shasum -a 256 -c SHA256SUMS.txt
pkg='./NoticeHub-0.4.9-build20-Graphite.pkg'
pkgutil --check-signature "$pkg"
xcrun stapler validate "$pkg"
spctl --assess --type install --verbose=2 "$pkg"
```

Do not bypass Gatekeeper. The installer includes Apple silicon and Intel binaries; Intel runtime, live Addigy pending updates, and true version-to-version upgrades have not yet been validated.

## Quick start

On managed Macs, [deploy the Notifications profile](docs/wiki/Notification-Permissions.md) before sending the first notice. On an unmanaged test Mac, install the matching app and helper, then open NoticeHub and allow notifications. Send one test notice from Terminal. The commands below use the independent distribution defaults; use the path for the package you installed.

```sh
cli='/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli'
sudo "$cli" send welcome-001 'IT Notices' 'This is a test notice.' info acknowledge
"$cli" unread-count
```

Dismiss the banner, then open NoticeHub to find the notice in history. The helper reporting **queued** does not prove the banner appeared. See [CLI commands and examples](docs/wiki/CLI.md) for replacing or removing a notice.

### Sending notices from MDM

On NoticeHub 0.5.0 or later, [copy a versioned template](scripts/templates/0.5.0/README.md)
into Addigy or Jamf. For routine one-time sends, edit the title, summary and
details; each Mac generates and logs its own ID. Use one explicit ID for
incident updates or a campaign you may need to retract. Keep scripts with
automatic IDs off recurring triggers. The [original templates](scripts/templates/README.md)
remain compatible with 0.4.9 build 20.

## Requirements

- macOS 13 or later and a package for your Mac’s architecture.
- A logged-in user for delivery, and local admin or MDM access to install and send.
- Optional: Root3 SupportApp 3.0.4 or later for its status badge; Addigy Prebuilt Apps for managed-update information.
- Building from source: Xcode with the macOS 26 SDK or newer and Python 3.9+. Developer ID distribution requires separate Application and Installer identities and Apple notarization.

## Customize

Start with the [branding and managed Settings guide](docs/wiki/Administration.md). Use the [branded builder](docs/wiki/Building.md) when distributing under a different bundle ID. Do not change the bundle ID of an existing managed app as if it were an upgrade; macOS treats it as a different app.

## Documentation

Browse the [GitHub Wiki](https://github.com/jerkenney/NoticeHub/wiki) or the [canonical documentation in this repository](docs/wiki/Home.md).

| If you want to… | Start here |
| --- | --- |
| Understand how notices reach the Mac | [Architecture and security](docs/wiki/Architecture.md) |
| Install, upgrade, or roll back | [Installation](docs/wiki/Installation.md) |
| Build, sign, or notarize | [Building](docs/wiki/Building.md) |
| Set up Addigy, Jamf, or Root3 | [MDM deployment](docs/wiki/MDM-Deployment.md) · [SupportApp](docs/wiki/SupportApp.md) |
| Configure first-notice delivery or choose an MDM script | [Notification permissions](docs/wiki/Notification-Permissions.md) · [Notification templates](docs/wiki/Notification-Templates.md) |
| Understand managed-update reminders | [Managed updates](docs/wiki/Managed-Updates.md) |
| Check a failure or plan a pilot | [Troubleshooting](docs/wiki/Troubleshooting.md) · [Limitations](docs/wiki/Limitations.md) |

The managed-update flow passed an isolated SQLite fixture test. Live validation of a pending Addigy app, reminder and resolution remains outstanding. NoticeHub does not install the updates itself.

## Contributing

See [Contributing](CONTRIBUTING.md) for the test suite and how to report an issue without exposing device or client data. Review the [changelog](CHANGELOG.md) for changes.

## License

The source code is available under the [MIT license](LICENSE). See [Artwork provenance](docs/Artwork-Provenance.md) for the origin and review status of the bundled images.
