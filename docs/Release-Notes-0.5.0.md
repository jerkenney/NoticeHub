# NoticeHub 0.5.0 Graphite, build 22 (internal review)

NoticeHub can now show a short summary in the native macOS banner and retain the full notice in the inbox. The positional message is still the full notice; opt in with `--summary`. Without it, the existing display behavior is unchanged. macOS controls banner dimensions and may truncate longer lines.

```bash
helper=/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli
sudo "$helper" send service-mail-01 'Microsoft 365 service disruption' \
  $'Outlook email delivery may be delayed.\n\nWe are monitoring Exchange Online and will post an update here.' \
  warning acknowledge --category systemDown \
  --summary 'Outlook email delivery may be delayed.'
```

The helper accepts a nonblank summary of up to 200 characters and 800 UTF-8 bytes. A summary also counts toward the existing encoded payload limit. Existing 0.4.9 deployments should continue using the build 20 scripts until the 0.5.0 helper is installed. Do not use `--summary` with build 20.

## Review and compatibility

- No change to the independent bundle identifier, package receipts, application icon, approved artwork, or managed storage paths.
- Same-ID updates still target the original notice; exact repeats are suppressed. The full message remains available under View Details.
- Existing Addigy and optional Root3 SupportApp workflows do not require a summary or a profile change.
- A queued notice is not proof that macOS displayed a banner. Notification settings, Focus and the active user session still control delivery.
- The public 0.4.9 build 20 release is unchanged. Build 22 is an internal candidate, not a published release. Retire build 21: its package carried root-only app permissions.

## Build 22 validation

- The universal installer contains arm64 and x86_64. Developer ID signing, Apple notarization, stapling and Gatekeeper assessment passed.
- Build 22 normalizes only the staged application bundle and checks the actual package modes before signing the installer. The permission check rejected the real build 21 payload.
- The signed public 0.4.9 build 20 upgraded in place on an isolated Apple silicon macOS VM. History and acknowledgments were unchanged; the same managed preferences remained effective. NoticeHub opened as the login user.
- The legacy script produced a native banner. A new notice displayed its short native summary and opened the matching longer inbox detail without implicitly acknowledging it. Managed Settings opened as configured; the Root3 badge appeared and cleared automatically.
- The Notifications profile was tested in the VM after manual installation. The earlier fresh-user test observed Notification Center delivery before manually starting NoticeHub, but not the temporary banner itself. Actual MDM delivery of the profile, live Addigy pending updates and Intel GUI runtime remain unverified. Passing both CI architectures does not replace Intel runtime testing.

## Standalone MDM templates

Routine templates now generate and log type-prefixed UUIDs by default.
Incidents and campaigns can retain an explicit shared ID; removal requires
the exact original ID. This is a template and documentation change only.
The signed build 22 installer and checksum are unchanged.
