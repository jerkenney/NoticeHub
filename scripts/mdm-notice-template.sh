#!/bin/bash
# Addigy Custom Script / Jamf Pro policy script / other root-run macOS MDM.
# Paste and edit these values before assigning to a single approved pilot Mac.
set -euo pipefail

# Keep the same ID when replacing or removing a notice. Use a fresh ID for a new notice.
operation='send' # send | remove
notice_id='pilot-maintenance-001'
title='Scheduled Wi-Fi maintenance'
message='Wi-Fi may briefly disconnect during the maintenance window.'
severity='info' # info | warning | urgent
action='acknowledge' # acknowledge | softwareUpdate (Apple System Settings, not Addigy)
category='maintenance' # general | restart | update | maintenance | security | success | systemDown | systemUp
deadline='' # ISO 8601 with seconds and zone, e.g. 2027-01-15T19:00:00-05:00; blank omits
duration_minutes='' # 1–1440; blank omits
show_severity='false' # true | false

[[ $EUID -eq 0 ]] || { echo 'Run as root through the approved MDM script workflow.' >&2; exit 4; }
# For a different signed brand, copy the exact helper path from that brand's workspace.
helper='/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli'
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
args=(send "$notice_id" "$title" "$message" "$severity" "$action" --category "$category")
if [[ -n "$deadline" ]]; then args+=(--due "$deadline"); fi
if [[ -n "$duration_minutes" ]]; then args+=(--minutes "$duration_minutes"); fi
if [[ "$show_severity" == true ]]; then args+=(--show-severity); fi
exec "$helper" "${args[@]}"
