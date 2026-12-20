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

## Send a routine notice without managing IDs

Copy the 0.5.0 General Announcement template. In **Notification Content**,
edit `TITLE`, `SUMMARY` and `DETAILS`; leave the blank ID under
**Notification Settings**. Run it once on the intended devices. No changes
are needed in **Automatic Configuration**.

Each Mac runs `/usr/bin/uuidgen` for itself and logs its own type-prefixed
ID. Running the same script again creates a separate notice. If your team
may need to amend or retract the notice across multiple Macs, instead set
the same explicit ID up front, for example `office-wifi-2027-01-15`.

- **Amend:** send the changed content with the original ID.
- **Incident updates:** use `mail-incident-2027-001` in outage, recovering
  and restored so they replace the same entry. Assign a new ID for a new incident.
- **Remove:** set the exact ID in Remove Notice. For a generated ID, look it up
  in the send log for the specific Mac. A blank removal ID is rejected.
- **Avoid repeat sends:** use once-only or on-demand jobs for automatic IDs.
  If a scheduled job is necessary, gate it on a real state change and use a
  stable ID. A newly generated ID bypasses same-ID duplicate suppression.

See the [standalone template guide](../../scripts/templates/0.5.0/README.md)
for examples. The MDM log's submission message is not proof of banner delivery.
