# NoticeHub 0.5.0 Graphite (proposed)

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
- The public 0.4.9 build 20 release is unchanged. Signing, notarizing and distributing a review installer are separate approval steps.

Before publication, validate native summary and full inbox detail in an isolated macOS session; upgrade from the real signed build 20; and confirm notice history, acknowledgement, branding, notification permission, Root3 badge and managed-update compatibility. Record Intel runtime and live Addigy results separately rather than inferring them from automated or fixture tests.
