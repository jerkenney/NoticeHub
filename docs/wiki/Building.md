# Building, signing and notarization

Use a Mac with full Xcode with the macOS 26 SDK or newer, and Python 3.9+. Check out the approved release source reference and confirm a clean tree. Use a signed, notarized production package. An unsigned or local review build is not a production installer.

```sh
xcodebuild -version
swift --version
git status --short
swift test
python3 -m unittest discover -s scripts/tests -v
python3 scripts/build-branded.py branding/default.json --with-root3
```

The unsigned review artifact is for inspection, not distribution. Omit `--with-root3` if you do not need the SupportApp job. The generated workspace path is printed at the end. To build a different brand, review `branding/example.json`, and run `python3 scripts/build-branded.py branding/example.json` for an unsigned sample. The builder creates separate brand workspaces and stable, brand-specific identifiers; do not reuse a previously deployed organization’s identity for a different organization. For the independent default integration, configure the app name as `NoticeHub`, bundle ID `com.cletechguy.noticehub`, and use `--with-root3` only when you need SupportApp. Build scripts inside each generated workspace use that build’s names and paths.

For authorized signed builds, use matching Developer ID Application and Installer identities from the local Keychain. First copy the sample configuration into a local, untracked file and replace its placeholder Team ID with the authorized Apple Developer Team ID. The `icon` path is relative to this JSON file. The builder needs the confirmed Team ID during generation: changing only a shell variable in an already generated placeholder workspace is not sufficient. Keep credentials and private configuration out of Git.

```sh
security find-identity -v -p codesigning
# Set SIGNING_IDENTITY, INSTALLER_IDENTITY and NOTARY_PROFILE locally.
# Omit --with-root3 if not packaging the supported standalone Root3 identity.
python3 scripts/build-branded.py /path/to/local-release.json --sign --notarize
# Use the exact signed package path printed by the build:
pkg='/path/to/dist/releases/NoticeHub-0.4.9.pkg'
pkgutil --check-signature "$pkg"
xcrun stapler validate "$pkg"
spctl --assess --type install --verbose=2 "$pkg"
shasum -a 256 "$pkg"
```

Use `--universal` to build an app and CLI with both arm64 and x86_64 slices. Inspect both binaries with `lipo -archs` and separately test on both Mac architectures before release. For custom brands, use the generated Root3 profile and script rather than the default profile. For side-by-side development, `branding/review-example.json` creates an unsigned review app with a separate app path, bundle and support files.

Notarization is per artifact. A valid signature is not proof of notarization; require Apple Accepted, a valid stapled ticket and Gatekeeper acceptance. Record the hash and submission ID. Protect any notary logs that contain local build paths.
