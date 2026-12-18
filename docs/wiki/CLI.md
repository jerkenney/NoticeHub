# CLI commands and notification templates

Use the installed helper at its fixed path. MDM already runs as root; omit `sudo` in the MDM job.

```sh
helper=/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli
sudo "$helper" send pilot-it-001 'IT notice' 'This is an approved test.' info acknowledge
sudo "$helper" send pilot-updates-001 'macOS update' 'Open Software Update when convenient.' warning softwareUpdate --category update --show-severity
sudo "$helper" remove pilot-it-001
"$helper" unread-count  # Run as the target, logged-in user; not root.
```

Use the [build 20 notification templates](Notification-Templates.md) for reusable scripts. Deploy the [Notifications profile](Notification-Permissions.md) before sending the first managed notice. The build 20 positional message is used by both the native banner and the inbox; it has no separate summary argument. For maintenance, choose `maintenance` + `acknowledge`. For restart, choose `restart` + `acknowledge`; this does not restart the Mac. Software Update opens Apple's settings, not Addigy. An optional deadline must be ISO 8601 with seconds/time zone; estimated duration is 1–1440 minutes. Allowed categories: general, restart, update, maintenance, security, success, systemDown, systemUp. Severity values: info, warning, urgent. Severity does not bypass Focus or lock-screen settings.

![A native macOS notification containing fictional scheduled-maintenance text](../screenshots/native-notification.png)

Clicking View Details opens the exact notice if still present. Acknowledge is local receipt only. Reusing an ID with modified content replaces it. Identical pending/delivered notices are suppressed; removing retracts the matching history row and banner. The automatic managed-update ID is reserved. Do not send secrets or commands as content.

Root-run send/remove exit codes: 0 queued, 2 invalid, 3 no eligible console user, 4 requires root, 5 operational failure. A failed kickstart can leave an already published queue entry; check before repeating. Exit 0 is not a delivery receipt.
