#!/bin/bash
# NoticeHub 0.5.0 or newer for summary support.
# Addigy, Jamf Pro, or any root-run macOS MDM.
set -euo pipefail

# === Notification Content ===
TITLE='Email service outage'
SUMMARY='Email delivery may be delayed.' # Optional native body; blank uses DETAILS.
DETAILS='We are investigating a mail service interruption. You can keep working, but some messages may take longer to arrive. We will update this notice when service recovers.'

# === Notification Settings ===
operation='send' # send | remove
notice_id='service-incident-001' # Set per incident or event; reuse it to replace the notice.
severity=urgent # info | warning | urgent
action=acknowledge # acknowledge | softwareUpdate (Apple System Settings, not Addigy)
category=systemDown # general | restart | update | maintenance | security | success | systemDown | systemUp
deadline='' # ISO 8601 with seconds and zone, e.g. 2027-01-15T19:00:00-05:00; blank omits
duration_minutes='' # 1–1440; blank omits
show_severity='false' # true | false

# === Automatic Configuration — No Changes Required ===
helper='/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli'

[[ $EUID -eq 0 ]] || { echo 'Run as root through the approved MDM script workflow.' >&2; exit 4; }
[[ -x "$helper" ]] || { echo 'Installed NoticeHub helper missing.' >&2; exit 5; }

# Match the helper's ASCII ID format before logging or submitting an explicit ID.
validate_notice_id() {
    local LC_ALL=C
    if [[ ! "$notice_id" =~ ^[A-Za-z0-9._-]{1,128}$ || "$notice_id" == noticehub.local.managed-updates ]]; then
        echo 'Use the exact ID (1-128 ASCII letters, digits, dots, underscores or hyphens). The managed updates ID is reserved.' >&2
        exit 2
    fi
}
case "$operation" in
    remove)
        validate_notice_id
        printf 'NoticeHub remove ID: %s\n' "$notice_id"
        if "$helper" remove "$notice_id"; then
            echo 'Removal submitted to the NoticeHub queue. Verify removal on the Mac.'
        else
            exit "$?"
        fi
        exit 0
        ;;
    send) ;;
    *) echo 'Use operation send or remove.' >&2; exit 2 ;;
esac

if [[ -z "$notice_id" ]]; then
    if ! generated_uuid=$(/usr/bin/uuidgen) ||
       [[ ! "$generated_uuid" =~ ^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$ ]]; then
        echo 'Could not generate a NoticeHub ID with /usr/bin/uuidgen; nothing was submitted.' >&2
        exit 6
    fi
    notice_id="outage-${generated_uuid}"
fi
validate_notice_id
case "$show_severity" in
    true|false) ;;
    *) echo 'Use show_severity true or false.' >&2; exit 2 ;;
esac
args=(send "$notice_id" "$TITLE" "$DETAILS" "$severity" "$action" --category "$category")
if [[ -n "$SUMMARY" ]]; then args+=(--summary "$SUMMARY"); fi
if [[ -n "$deadline" ]]; then args+=(--due "$deadline"); fi
if [[ -n "$duration_minutes" ]]; then args+=(--minutes "$duration_minutes"); fi
if [[ "$show_severity" == true ]]; then args+=(--show-severity); fi
printf 'NoticeHub send ID: %s\n' "$notice_id"
if "$helper" "${args[@]}"; then
    echo 'Submitted to the NoticeHub queue. Notification delivery is not confirmed.'
else
    exit "$?"
fi
