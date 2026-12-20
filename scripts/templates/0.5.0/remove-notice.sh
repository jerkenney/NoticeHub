#!/bin/bash
# NoticeHub 0.5.0 or newer for summary support.
# Addigy, Jamf Pro, or any root-run macOS MDM.
set -euo pipefail

# === Notification Content ===
# None. Removal uses the exact ID, not the notice title.

# === Notification Settings ===
notice_id='' # Required. Copy the original ID from the MDM send log.

# === Automatic Configuration — No Changes Required ===
helper='/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli'

[[ $EUID -eq 0 ]] || { echo 'Run as root through the approved MDM script workflow.' >&2; exit 4; }
[[ -x "$helper" ]] || { echo 'Installed NoticeHub helper missing.' >&2; exit 5; }
[[ "$notice_id" =~ [^[:space:]] ]] || { echo 'Set notice_id to the exact ID of the notice to remove.' >&2; exit 2; }
printf 'NoticeHub remove ID: %s\n' "$notice_id"
if "$helper" remove "$notice_id"; then
    echo 'Removal submitted to the NoticeHub queue. Verify removal on the Mac.'
else
    exit "$?"
fi
