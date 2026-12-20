#!/bin/bash
# Addigy Custom Script / Jamf Pro policy script / other root-run macOS MDM.
# NoticeHub 0.5.0 or newer. Edit variables before assigning.
# This notice does not restart the Mac.
# A successful queue submission does not prove a native banner was delivered.
set -euo pipefail

helper='/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli'
# Keep the same ID when replacing or removing a notice. Use a fresh ID for a new notice.
operation='send' # send | remove
notice_id=restart-001
TITLE='Restart required'
SUMMARY='Save your work and restart your Mac.' # Optional native body; blank uses DETAILS.
DETAILS='Save open work, close your apps, and choose Restart from the Apple menu when ready. This notice does not restart your Mac.'
severity=warning # info | warning | urgent
action=acknowledge # acknowledge | softwareUpdate (Apple System Settings, not Addigy)
category=restart # general | restart | update | maintenance | security | success | systemDown | systemUp
deadline='' # ISO 8601 with seconds and zone, e.g. 2027-01-15T19:00:00-05:00; blank omits
duration_minutes='' # 1–1440; blank omits
show_severity='false' # true | false

[[ $EUID -eq 0 ]] || { echo 'Run as root through the approved MDM script workflow.' >&2; exit 4; }
[[ -x "$helper" ]] || { echo 'Installed NoticeHub helper missing.' >&2; exit 5; }
case "$operation" in
    remove) exec "$helper" remove "$notice_id" ;;
    send) ;;
    *) echo 'Use operation send or remove.' >&2; exit 2 ;;
esac
case "$show_severity" in
    true|false) ;;
    *) echo 'Use show_severity true or false.' >&2; exit 2 ;;
esac
args=(send "$notice_id" "$TITLE" "$DETAILS" "$severity" "$action" --category "$category")
if [[ -n "$SUMMARY" ]]; then args+=(--summary "$SUMMARY"); fi
if [[ -n "$deadline" ]]; then args+=(--due "$deadline"); fi
if [[ -n "$duration_minutes" ]]; then args+=(--minutes "$duration_minutes"); fi
if [[ "$show_severity" == true ]]; then args+=(--show-severity); fi
exec "$helper" "${args[@]}"
