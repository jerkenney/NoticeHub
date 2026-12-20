# Notification templates

The [build 20 template collection](../../scripts/templates/README.md) contains standalone Bash scripts for test notices, service outages, recovery and restoration, maintenance, restart reminders, macOS updates, security advisories, general announcements, positive updates, notice removal, and custom notices.

1. [Deploy the Notifications profile](Notification-Permissions.md) before sending your first managed notice.
2. Copy the script and edit the variables at the top. Keep the text short and neutral, and keep severity subtitles hidden unless they genuinely help. Optional deadlines use ISO 8601 with seconds and time zone; estimated durations are in minutes.
3. Add the script to a narrowly scoped root-run Addigy or Jamf job. Use the same incident ID for outage, recovery, and restoration so updates replace the original notice rather than creating three unrelated rows.
4. Confirm both the script's exit status and what the signed-in user sees. A successful queue submission is not proof a banner appeared.

Restart notices are reminders only; they do not restart the Mac. The Software Update action opens Apple's settings. The build 20 CLI uses one message for both the banner and notice body; do not use newer CLI options with these templates. See the [CLI reference](CLI.md) for commands, actions, categories and exit codes.


## Summary and detail templates (0.5.0 and later)

Use the [0.5.0 templates](../../scripts/templates/0.5.0/README.md) only after the
helper is upgraded. Set `TITLE` for both views, `SUMMARY` for the native banner,
and `DETAILS` for the inbox. A blank `SUMMARY` omits the optional flag and keeps
the legacy display behavior. Templates include editable examples and hide severity subtitles by default. The scripts at the original path remain build
20-compatible.
