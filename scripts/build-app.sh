#!/bin/bash
# Purpose: Build a local app, or Developer ID sign when SIGNING_IDENTITY is set.
# Build verification is not UI/MDM verification. Requires Swift and codesign.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "${NOTICEHUB_UNIVERSAL:-0}" == 1 ]]; then
    swift build -c release --arch arm64 --arch x86_64
    bin="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"
    for executable in noticehub-app noticehub-cli; do
        archs="$(/usr/bin/lipo -archs "$bin/$executable")"
        [[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]] || {
            echo "Missing universal slices for $executable: $archs" >&2; exit 1;
        }
    done
else
    swift build -c release
    bin="$(swift build -c release --show-bin-path)"
fi
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
app="$PWD/dist/build/$version/NoticeHub.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/noticehub-app" "$app/Contents/MacOS/noticehub-app"
cp "Resources/NoticeHub.icns" "$app/Contents/Resources/NoticeHub.icns"
cp Resources/RestartLight.png Resources/RestartDark.png Resources/SignalLight.png Resources/SignalDark.png "$app/Contents/Resources/"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp "$bin/noticehub-cli" dist/noticehub-cli
if [[ -n "${SIGNING_IDENTITY:-}" ]]; then
    : "${TEAM_ID:?Set the confirmed Apple Developer Team ID}"
    [[ "$TEAM_ID" =~ ^[A-Z0-9]{10}$ ]] || { echo "Invalid Team ID" >&2; exit 1; }
    [[ "$SIGNING_IDENTITY" == "Developer ID Application: "*" ($TEAM_ID)" ]] || { echo "Application identity/team mismatch." >&2; exit 1; }
    codesign --force --sign "$SIGNING_IDENTITY" --options runtime --timestamp --identifier com.cletechguy.noticehub.helper dist/noticehub-cli
    codesign --force --sign "$SIGNING_IDENTITY" --options runtime --timestamp "$app"
    requirement="anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"$TEAM_ID\""
    codesign --verify --strict -R "=$requirement and identifier \"com.cletechguy.noticehub\"" "$app"
    codesign --verify --strict -R "=$requirement and identifier \"com.cletechguy.noticehub.helper\"" dist/noticehub-cli
    echo "Developer ID app and helper built for team $TEAM_ID; notarization still required."
else
    codesign --force --sign - dist/noticehub-cli
    codesign --force --sign - "$app"
    echo "Built $app (ad-hoc signed; NOT a signed release)."
fi
