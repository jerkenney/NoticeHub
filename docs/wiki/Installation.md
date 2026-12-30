# Installation, upgrades and removal

Use an installer supplied by your organization or signed by the release publisher. Install only after approval. Keep the prior accepted installer, current SupportApp configuration and NoticeHub policies for rollback. Pause MDM notice policies before removal. If a different application already owns `/Applications/NoticeHub.app`, stop: the production installer must not replace it. Use an appropriately isolated review configuration on a test Mac instead. Keep scripts in `/Library/Management/Scripts`; **do not move the helper or queue**.

```sh
pkg='/path/to/NoticeHub-0.5.0-build22-Review.pkg'  # Or your approved release package.
shasum -a 256 "$pkg"  # Compare against the verified release manifest.
pkgutil --check-signature "$pkg"
xcrun stapler validate "$pkg"
spctl --assess --type install --verbose=2 "$pkg"
sudo /usr/sbin/installer -pkg "$pkg" -target /
```

Expect **Notarized Developer ID**. Upgrade the app and helper together. The installer is intended to preserve shared directory metadata and installs the app at `/Applications/NoticeHub.app`, CLI at `/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli`, queue at `/Library/NoticeHub/com.cletechguy.noticehub/Queue`, an Aqua LaunchAgent, and optionally the [SupportApp](SupportApp.md) status script and background job. No launch or permission prompt is intentionally triggered by installation. Open the inbox as the test user and grant notifications in System Settings if needed. Check About for your expected version and build, then test a new notice and unread clearing.

## Build 19 lifecycle validation

On an isolated Apple silicon macOS 26.5 guest, the same signed build 19 reinstalled successfully. History, acknowledgments, and branding matched the pre-reinstall bytes. A fresh native banner then arrived without notification permissions being changed.

Removal verification confirmed that `uninstall.sh` removed the NoticeHub app, helper, queue, LaunchAgent and LaunchDaemon jobs, Root3 status script, and NoticeHub package receipts. It preserved per-user history, acknowledgments, and branding. An unrelated file and an unrelated management script retained their contents and modes, and shared-directory metadata was unchanged. The SupportApp executable and code signature, installed configuration profiles, and managed preference files present before removal were unchanged. The loaded test SupportApp profile was left in place to confirm that the uninstaller does not manage profiles.

## Validate an upgrade

Use a previously signed installer with the same bundle identity, team, and helper paths. Seed harmless notices and capture the baseline app version, history, relevant preferences, and one unrelated file in the shared management scripts directory. Upgrade to the new package without removing the older version first. Verify the new app and helper, notice delivery, retained history and preferences, and the unrelated file and directory permissions. A same-build reinstall checks replacement only; it does not validate version migration. A genuine upgrade from the signed public 0.4.9 build 20 to the internal 0.5.0 build 22 passed in an Apple silicon macOS VM. The app opened as the login user; saved notices, acknowledgments and managed preferences were retained. Existing native notification and optional SupportApp behavior remained available. Do not use build 21: it installed the app with root-only permissions. Do not substitute an in-place upgrade for cross-distribution migration.

## Rollback or removal

First pause package/script policies and remove or restore only the NoticeHub tile in the existing managed SupportApp profile. Consider other signed-in accounts. Use the release's reviewed `uninstall.sh`; uninstall removes the app, installed helper/queue and launch jobs. Queued notices are lost. It normally leaves per-user history, branding, notification preferences and existing Notification Center entries intact. No unrelated management scripts should be removed.

```sh
sudo /bin/bash "/path/to/approved/uninstall.sh" --remove
```

If rolling back, verify the saved prior installer using the same three signature/ticket/assessment checks; then install it and restore its compatible SupportApp profile. Do not assume an older package installs over a newer one: bundle version checks can block downgrade. Test rollback on the approved pilot first; verify its version, agent, profile, and a fresh test notice before any rollout.
