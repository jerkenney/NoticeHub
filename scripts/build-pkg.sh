#!/bin/bash
# Purpose: Stage fixed paths and build an installer; never install it.
# Requires pkgbuild/productsign. --unsigned-review produces a non-deployable inspection artifact.
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-signed}"
[[ "$mode" == signed || "$mode" == --unsigned-review ]] || exit 2
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
app="$PWD/dist/build/$version/NoticeHub.app"
[[ -d "$app" && -x dist/noticehub-cli ]] || { echo "Build the app first." >&2; exit 1; }
if [[ "$mode" == signed ]]; then
    : "${TEAM_ID:?Set TEAM_ID}" "${INSTALLER_IDENTITY:?Set Developer ID Installer identity}"
    [[ "$TEAM_ID" =~ ^[A-Z0-9]{10}$ ]] || exit 1
    # Signed packages must carry a configured signer in both install and uninstall checks.
    /usr/bin/grep -Fq "certificate leaf[subject.OU] = \"$TEAM_ID\"" packaging/scripts/preinstall || { echo "Generate a branded workspace with this Team ID before signing." >&2; exit 1; }
    requirement="anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"$TEAM_ID\""
    codesign --verify --strict -R "=$requirement and identifier \"com.cletechguy.noticehub\"" "$app"
    codesign --verify --strict -R "=$requirement and identifier \"com.cletechguy.noticehub.helper\"" dist/noticehub-cli
    # Require the exact Installer identity for this team before building.
    [[ "$INSTALLER_IDENTITY" == "Developer ID Installer: "*" ($TEAM_ID)" ]] || { echo "Installer identity/team mismatch." >&2; exit 1; }
fi
stage="$(mktemp -d "$PWD/dist/pkg-stage.XXXXXX")"
# Keep staging for inspection; outputs are ignored by Git.
mkdir -p "$stage/root/Applications" "$stage/root/Library/NoticeHub/com.cletechguy.noticehub" "$stage/root/Library/LaunchAgents"
staged_app="$stage/root/Applications/NoticeHub.app"
/usr/bin/ditto "$app" "$staged_app"
# ditto preserves source modes. Normalize only the staged app so a
# private build (umask 077) never becomes a root-only installation.
/bin/chmod -R u=rwX,go=rX "$staged_app"
if [[ "$mode" == signed ]]; then
    /usr/bin/codesign --verify --strict -R "=$requirement and identifier \"com.cletechguy.noticehub\"" "$staged_app"
fi
/usr/bin/install -m 755 dist/noticehub-cli "$stage/root/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli"
/usr/bin/install -m 644 Resources/com.cletechguy.noticehub.agent.plist "$stage/root/Library/LaunchAgents/com.cletechguy.noticehub.agent.plist"
cat > "$stage/components.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><array><dict>
<key>RootRelativeBundlePath</key><string>NoticeHub.app</string>
<key>BundleIsRelocatable</key><false/>
<key>BundleHasStrictIdentifier</key><true/>
<key>BundleIsVersionChecked</key><true/>
<key>BundleOverwriteAction</key><string>upgrade</string>
</dict></array></plist>
PLIST
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
# Separate component roots avoid packaging /Applications or /Library themselves.
# The resulting product is still one Installer-signed PKG for Addigy.
mkdir -p "$stage/preflight" "$stage/postflight" "$stage/components"
cp packaging/scripts/preinstall "$stage/preflight/preinstall"
cp packaging/scripts/postinstall "$stage/postflight/postinstall"
/usr/bin/pkgbuild --root "$stage/root/Applications" --scripts "$stage/preflight" --component-plist "$stage/components.plist" --identifier com.cletechguy.noticehub.pkg --version "$version" --install-location /Applications --ownership recommended --min-os-version 13.0 "$stage/components/app.pkg"
# Inspect actual archived modes, not just the writable staging tree.
# Run this gate before signing the product installer.
/usr/sbin/pkgutil --expand "$stage/components/app.pkg" "$stage/app-payload-audit"
/usr/bin/lsbom -p fm "$stage/app-payload-audit/Bom" | /usr/bin/awk -F '\t' '
    $1 == "./NoticeHub.app" { app = ($2 == "40755") }
    $1 == "./NoticeHub.app/Contents/Info.plist" { plist = ($2 == "100644") }
    $1 == "./NoticeHub.app/Contents/MacOS/noticehub-app" { binary = ($2 == "100755") }
    $1 ~ /^\.\/NoticeHub\.app(\/|$)/ && $2 !~ /^(40755|100644|100755)$/ {
        print "Unexpected app payload mode: " $1 " " $2 > "/dev/stderr"
        bad = 1
    }
    END {
        if (bad || !(app && plist && binary)) {
            print "NoticeHub app payload permissions check failed." > "/dev/stderr"
            exit 1
        }
    }
'
echo "Verified archived app permissions."
/usr/bin/pkgbuild --root "$stage/root/Library/NoticeHub/com.cletechguy.noticehub" --identifier com.cletechguy.noticehub.helper.pkg --version "$version" --install-location /Library/NoticeHub/com.cletechguy.noticehub --ownership recommended --min-os-version 13.0 "$stage/components/helper.pkg"
/usr/bin/pkgbuild --root "$stage/root/Library/LaunchAgents" --scripts "$stage/postflight" --identifier com.cletechguy.noticehub.agent.pkg --version "$version" --install-location /Library/LaunchAgents --ownership recommended --min-os-version 13.0 "$stage/components/agent.pkg"
# Optional Root3 integration. The script is embedded in the component's
# installer scripts archive so no package payload sets Management/Scripts metadata.
root3_choice=''
root3_reference=''
if [[ "${ENABLE_ROOT3:-0}" == 1 && -f Resources/com.cletechguy.noticehub.root3-status.plist ]]; then
    mkdir -p "$stage/root3-scripts" "$stage/root3-daemons"
    /usr/bin/install -m 0755 packaging/scripts/root3-preinstall "$stage/root3-scripts/preinstall"
    /usr/bin/install -m 0755 packaging/scripts/root3-postinstall "$stage/root3-scripts/postinstall"
    /usr/bin/install -m 0755 scripts/noticehub-root3-status.sh "$stage/root3-scripts/noticehub-root3-status.sh"
    /usr/bin/install -m 0644 Resources/com.cletechguy.noticehub.root3-status.plist "$stage/root3-daemons/"
    /usr/bin/pkgbuild --root "$stage/root3-daemons" --scripts "$stage/root3-scripts" --identifier com.cletechguy.noticehub.root3-status.pkg --version "$version" --install-location /Library/LaunchDaemons --ownership recommended --min-os-version 13.0 "$stage/components/root3-status.pkg"
    root3_choice='<pkg-ref id="com.cletechguy.noticehub.root3-status.pkg"/>'
    root3_reference="<pkg-ref id=\"com.cletechguy.noticehub.root3-status.pkg\" version=\"$version\" auth=\"Root\">root3-status.pkg</pkg-ref>"
fi
# Installer otherwise evaluates this distribution under Rosetta on Apple silicon.
# Advertise only architectures supported by both executable payloads.
app_executable="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")"
[[ -n "$app_executable" && "$app_executable" != */* ]] || { echo "Invalid app executable name." >&2; exit 1; }
app_archs="$(/usr/bin/lipo -archs "$app/Contents/MacOS/$app_executable")"
cli_archs="$(/usr/bin/lipo -archs dist/noticehub-cli)"
host_archs=''
for arch in x86_64 arm64; do
    if [[ " $app_archs " == *" $arch "* && " $cli_archs " == *" $arch "* ]]; then
        host_archs="${host_archs:+$host_archs,}$arch"
    fi
done
[[ -n "$host_archs" ]] || { echo "App and CLI have no common supported architecture." >&2; exit 1; }
cat > "$stage/Distribution" <<XML
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="1">
  <title>NoticeHub</title>
  <options customize="never" require-scripts="false" rootVolumeOnly="true" hostArchitectures="$host_archs"/>
  <domains enable_localSystem="true" enable_currentUserHome="false" enable_anywhere="false"/>
  <volume-check><allowed-os-versions><os-version min="13.0"/></allowed-os-versions></volume-check>
  <choices-outline><line choice="all"/></choices-outline>
  <choice id="all" visible="false" title="NoticeHub">
    <pkg-ref id="com.cletechguy.noticehub.pkg"/>
    <pkg-ref id="com.cletechguy.noticehub.helper.pkg"/>
    <pkg-ref id="com.cletechguy.noticehub.agent.pkg"/>
    $root3_choice
  </choice>
  <pkg-ref id="com.cletechguy.noticehub.pkg" version="$version" auth="Root">app.pkg</pkg-ref>
  <pkg-ref id="com.cletechguy.noticehub.helper.pkg" version="$version" auth="Root">helper.pkg</pkg-ref>
  <pkg-ref id="com.cletechguy.noticehub.agent.pkg" version="$version" auth="Root">agent.pkg</pkg-ref>
$root3_reference
</installer-gui-script>
XML
unsigned="$stage/unsigned.pkg"
/usr/bin/productbuild --distribution "$stage/Distribution" --package-path "$stage/components" "$unsigned"
if [[ "$mode" == --unsigned-review ]]; then
    cp "$unsigned" "dist/NoticeHub-$version-UNSIGNED-REVIEW.pkg"
    echo "Created UNSIGNED-REVIEW.pkg for inspection only; do not deploy."
else
    mkdir -p dist/releases
    output="dist/releases/NoticeHub-$version.pkg"
    /usr/bin/productsign --sign "$INSTALLER_IDENTITY" --timestamp "$unsigned" "$output"
    /usr/sbin/pkgutil --check-signature "$output"
    echo "Signed package: $output; notarization/stapling still required."
fi
