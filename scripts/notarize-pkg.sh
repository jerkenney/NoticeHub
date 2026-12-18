#!/bin/bash
# Purpose: Submit signed pilot PKG to Apple, require acceptance, staple and assess.
# Credentials must already be in Keychain. Never pass a password/API key here.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${NOTARY_PROFILE:?Set the name of an existing notarytool Keychain profile}" "${TEAM_ID:?Set TEAM_ID}"
[[ "$TEAM_ID" =~ ^[A-Z0-9]{10}$ ]] || exit 1
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
pkg="$PWD/dist/releases/NoticeHub-$version.pkg"
[[ -f "$pkg" ]] || exit 1
signature="$(/usr/sbin/pkgutil --check-signature "$pkg")"
[[ "$signature" == *"Developer ID Installer: "*" ($TEAM_ID)"* ]] || { echo "Package signing team/type mismatch." >&2; exit 1; }
# notarytool non-success alone is not enough; explicitly require status Accepted.
result="$PWD/dist/notary-result.plist"
xcrun notarytool submit "$pkg" --keychain-profile "$NOTARY_PROFILE" --wait --output-format plist > "$result"
status="$(/usr/libexec/PlistBuddy -c 'Print :status' "$result")"
submission="$(/usr/libexec/PlistBuddy -c 'Print :id' "$result")"
xcrun notarytool log "$submission" --keychain-profile "$NOTARY_PROFILE" "$PWD/dist/notary-log.json"
[[ "$status" == Accepted ]] || { echo "Notarization not accepted; inspect dist/notary-log.json." >&2; exit 1; }
xcrun stapler staple "$pkg"
xcrun stapler validate "$pkg"
/usr/sbin/spctl --assess --type install --verbose=2 "$pkg"
/usr/bin/shasum -a 256 "$pkg" > "$pkg.sha256"
echo "Notarized and stapled package ready for review: $pkg (not installed or deployed)."
