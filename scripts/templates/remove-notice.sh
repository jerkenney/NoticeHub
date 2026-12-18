#!/bin/bash
# NoticeHub 0.4.9 Graphite build 20 or newer.
# Run using Addigy, Jamf Pro, or another root-run macOS MDM.
set -euo pipefail

helper='/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli'
notice_id='noticehub-test-001' # Use the exact ID of the notice to remove.

[[ $EUID -eq 0 ]] || { echo 'Run as root through the approved MDM script workflow.' >&2; exit 4; }
[[ -x "$helper" ]] || { echo 'Installed NoticeHub helper missing.' >&2; exit 5; }
exec "$helper" remove "$notice_id"
