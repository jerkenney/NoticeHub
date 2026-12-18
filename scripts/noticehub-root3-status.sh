#!/bin/bash
# Publish the active console user's NoticeHub unread count to Root3 SupportApp.
# Called by the Extension's OnAppearAction and the installed root launch daemon.
set -euo pipefail

[[ $EUID -eq 0 ]] || exit 4
extension_id='noticehub-unread'
preferences='/Library/Preferences/nl.root3.support.plist'
managed='/Library/Managed Preferences/nl.root3.support.plist'
helper='/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli'

case "${1:-}" in
    --background)
        # Leave systems without the intended device-scoped Root3 profile alone.
        [[ -r "$managed" ]] || exit 0
        [[ $(/usr/bin/defaults read "$managed" StatusBarIconNotifierEnabled 2>/dev/null) == 1 ]] || exit 0
        /usr/bin/plutil -extract Rows json -o - "$managed" 2>/dev/null |
            /usr/bin/grep -E '"ExtensionID"[[:space:]]*:[[:space:]]*"noticehub-unread"' >/dev/null || exit 0
        ;;
    --refresh|'') ;;
    --locked) ;;
    *) exit 2 ;;
esac
# Serialize the popover callback and background refresh. A losing caller can
# leave the result to the active publisher or the next scheduled refresh.
if [[ "${1:-}" != --locked ]]; then
    exec /usr/bin/lockf -k -t 0 /var/run/com.cletechguy.noticehub.root3-status.lock "$0" --locked
fi

uid=$(/usr/bin/stat -f '%u' /dev/console)
value='Open notices'
badge=0
if [[ $uid =~ ^[0-9]+$ ]] && (( uid >= 500 )); then
    value='Notice status unavailable'
    if count=$(/usr/bin/sudo -n -H -u "#$uid" -- "$helper" unread-count) &&
       [[ $count =~ ^(0|[1-9][0-9]?)$ ]] && (( count <= 50 )); then
        if (( count > 0 )); then
            value="$count unread"
            badge=1
        else
            value='No unread notices'
        fi
    fi
fi
# Do not publish the previous user's count if the console switched during read.
[[ $(/usr/bin/stat -f '%u' /dev/console) == "$uid" ]] || exit 0

if [[ $(/usr/bin/defaults read "$preferences" "$extension_id" 2>/dev/null || true) != "$value" ]]; then
    /usr/bin/defaults write "$preferences" "$extension_id" -string "$value"
fi
if [[ $(/usr/bin/defaults read "$preferences" "${extension_id}_alert" 2>/dev/null || true) != "$badge" ]]; then
    if (( badge )); then flag=true; else flag=false; fi
    /usr/bin/defaults write "$preferences" "${extension_id}_alert" -bool "$flag"
fi
