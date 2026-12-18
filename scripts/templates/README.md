# MDM notification templates

The standalone scripts in this directory require NoticeHub 0.4.9 Graphite build 20
or newer. Run via Addigy Custom Scripts, a Jamf Pro policy, or another root-run
macOS management tool. Configure the Notifications profile before sending the
first managed notice, and pilot on one approved Mac before wider deployment.

- Delivery check: `test-notification.sh`
- Incident lifecycle: `service-outage.sh`, `service-recovering.sh`, `service-restored.sh`
- Planned work: `scheduled-maintenance.sh`, `restart-required.sh`, `macos-update.sh`
- Other communication: `security-advisory.sh`, `general-announcement.sh`, `success-notice.sh`
- Advanced: `remove-notice.sh`, `custom-notification.sh`

Edit the variables near the top. For each incident, use the same unique
`notice_id` throughout all three stages so the next stage replaces the existing
notice. Assign a new ID to an unrelated notice. A successful queue submission
does not prove banner delivery; verify it with an active user on the pilot Mac.
Restart notices do not restart the Mac. The software update action opens Apple's
Software Update settings, not Addigy Self Service. Severity subtitles are
hidden by default; set `show_severity='true'` to opt in.
