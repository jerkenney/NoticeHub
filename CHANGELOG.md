# Changelog

## 0.5.0 Graphite (unreleased)

- Added optional `--summary` for a concise native notification body without shortening the full message in the inbox.
- Existing scripts, notice IDs, acknowledgments, history and branding continue to use the same distribution identity and format. Without `--summary`, the full positional message remains the banner body.
- The Graphite interface, icon, artwork, optional SupportApp integration and Addigy managed-update behavior are unchanged.

## 0.4.9 Graphite

- Build 20 replaces four decorative restart and Signal illustrations with documented, project-original artwork. It retains the app icon and NoticeHub’s behavior.

- Added a compact history view that distinguishes unread, acknowledged and resolved notices.
- Added read-only Addigy pending-app summaries and a once-per-day reminder. Opening the inbox refreshes the summary silently. A confirmed empty list resolves the rolling notice; a read failure does not.
- Removed the standalone NoticeHub menu bar item. Optional Root3 SupportApp integration supplies the tile and unread badge.
- Moved administrative settings out of the inbox and kept access controlled by the existing managed policy.
- Updated AppKit foreground handoff without adding a retry timer. Native notification actions can open the matching notice.
- Added reusable MDM notice templates. Restart and additional predefined actions remain future work.

The isolated Addigy fixture has passed; live pending-update validation remains outstanding. The independent build 20 is available in the initial public beta.
