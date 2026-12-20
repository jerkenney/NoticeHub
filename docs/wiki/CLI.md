# CLI commands and notification templates

Use the installed helper at its fixed path. MDM already runs as root; omit `sudo` in the MDM job.

```sh
helper=/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli
sudo "$helper" send pilot-it-001 'IT notice' 'This is an approved test.' info acknowledge
sudo "$helper" send pilot-updates-001 'macOS update' 'Open Software Update when convenient.' warning softwareUpdate --category update --show-severity
sudo "$helper" remove pilot-it-001
"$helper" unread-count  # Run as the target, logged-in user; not root.
```

Use the [version-appropriate notification templates](Notification-Templates.md) for reusable scripts. Deploy the [Notifications profile](Notification-Permissions.md) before sending the first managed notice. The build 20 positional message is used by both the native banner and the inbox; it has no separate summary argument. For maintenance, choose `maintenance` + `acknowledge`. For restart, choose `restart` + `acknowledge`; this does not restart the Mac. Software Update opens Apple's settings, not Addigy. An optional deadline must be ISO 8601 with seconds/time zone; estimated duration is 1–1440 minutes. Allowed categories: general, restart, update, maintenance, security, success, systemDown, systemUp. Severity values: info, warning, urgent. Severity does not bypass Focus or lock-screen settings.

## Optional banner summary (0.5.0 and later)

`--summary TEXT` changes only the native banner body. Keep the full message,
including line breaks, in the positional message so it appears in the inbox.
Omit the flag to use that full message as the banner body too. A supplied
summary must be nonblank, no more than 200 characters and 800 UTF-8 bytes,
and fit with the details in the existing encoded payload limit.

```bash
sudo "$helper" send service-mail-01 'Mail service disruption' \
  $'Email delivery may be delayed.\n\nWe are monitoring the service and will update this notice.' \
  warning acknowledge --category systemDown \
  --summary 'Email delivery may be delayed.'
```

Do not pass `--summary` to the 0.4.9 build 20 helper; use the build 20 templates
until the helper is upgraded.

![A native macOS notification containing fictional scheduled-maintenance text](../screenshots/native-notification.png)

Clicking View Details opens the exact notice if still present. Acknowledge is local receipt only. Reusing an ID with modified content replaces it. Identical pending/delivered notices are suppressed; removing retracts the matching history row and banner. The automatic managed-update ID is reserved. Do not send secrets or commands as content.

Root-run send/remove exit codes: 0 queued, 2 invalid, 3 no eligible console user, 4 requires root, 5 operational failure. A failed kickstart can leave an already published queue entry; check before repeating. Exit 0 is not a delivery receipt.

## How templates choose an ID (0.5.0)

The CLI syntax is unchanged: `send` and `remove` take an ID. The standalone
scripts fill a blank **send** ID before calling the helper, e.g.
`announcement-<UUID>`. A **remove** must have the exact original ID. Copy it
from the send log; share an explicit ID across Macs when you need one follow-up
script to update or remove the notice everywhere. For one-time vs. recurring
execution and a worked incident example, see [Notification Templates](Notification-Templates.md).
