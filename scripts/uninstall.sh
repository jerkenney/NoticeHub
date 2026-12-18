#!/bin/bash
# Purpose: Remove only this signed distribution and unload its user agents.
# DESTRUCTIVE when invoked with --remove; not executed during preparation.
# Requires root. Removal on a pilot Mac remains unverified.
set -euo pipefail
[[ $EUID -eq 0 && "${1:-}" == --remove ]] || { echo "Usage: sudo $0 --remove" >&2; exit 2; }
for path in /Library/NoticeHub /Library/NoticeHub/com.cletechguy.noticehub "/Applications/NoticeHub.app"; do
    [[ ! -L "$path" ]] || { echo "Refusing symlink: $path" >&2; exit 1; }
done
# Fail closed before removing anything if another signed app occupies this path.
current="/Applications/NoticeHub.app"
if [[ -e "$current" ]]; then
    /usr/bin/codesign --verify --strict -R '=anchor apple generic and certificate leaf[subject.OU] = "UNSETTEAM0" and identifier "com.cletechguy.noticehub"' "$current"
fi
# Begin optional Root3 removal (omitted when not included).
if /usr/sbin/pkgutil --pkg-info com.cletechguy.noticehub.root3-status.pkg >/dev/null 2>&1; then
for path in /Library/Management /Library/Management/Scripts /Library/Management/Scripts/noticehub-root3-status.sh /Library/LaunchDaemons/com.cletechguy.noticehub.root3-status.plist; do
    [[ ! -L "$path" ]] || { echo "Refusing symlink: $path" >&2; exit 1; }
done
root3_service=system/com.cletechguy.noticehub.root3-status
if /bin/launchctl print "$root3_service" >/dev/null 2>&1; then
    /bin/launchctl bootout "$root3_service"
fi
/bin/rm -f /Library/LaunchDaemons/com.cletechguy.noticehub.root3-status.plist /Library/Management/Scripts/noticehub-root3-status.sh
/usr/sbin/pkgutil --forget com.cletechguy.noticehub.root3-status.pkg >/dev/null 2>&1 || true
# Leave shared directories and other Root3 keys intact. Remove the managed tile separately.
fi
# End optional Root3 removal.
# Include inactive logged-in user sessions, without changing any other services.
while read -r uid; do
    [[ "$uid" -ge 500 ]] || continue
    /bin/launchctl bootout "gui/$uid/com.cletechguy.noticehub.agent" 2>/dev/null || true
done < <(/bin/ps -axo uid= | /usr/bin/sort -un)
/bin/rm -f /Library/LaunchAgents/com.cletechguy.noticehub.agent.plist
/bin/rm -rf "/Applications/NoticeHub.app" /Library/NoticeHub/com.cletechguy.noticehub
for receipt in com.cletechguy.noticehub.pkg com.cletechguy.noticehub.helper.pkg com.cletechguy.noticehub.agent.pkg; do
    /usr/sbin/pkgutil --forget "$receipt" >/dev/null 2>&1 || true
done
# Leave the shared NoticeHub parent and per-user notification preferences intact.
echo "NoticeHub files removed. User preferences and existing Notification Center entries are retained."
