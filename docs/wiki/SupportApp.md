# Root3 SupportApp and automatic unread badge



Use SupportApp 3.0.4 or later (3.0.5 or later recommended); [Root3 3.0.4](https://github.com/root3nl/SupportApp/releases/tag/v3.0.4) corrected a stuck badge and warns that dots in an Extension ID prevent the menu bar notifier from updating. Build with `--with-root3` for the standard distribution or a supported custom branded configuration with its generated extension and script paths. NoticeHub has no standalone menu bar icon. SupportApp integration is optional; users can also open NoticeHub from Applications or a banner.

![Orange unread indicator on the Root3 SupportApp menu bar icon](../screenshots/root3-unread-badge.png)

This capture shows the unread indicator with the popover closed, using SupportApp 3.0.5 and a fictional test notice.

In Addigy, edit the **existing device-scoped SupportApp managed profile** for preference domain `nl.root3.support`. Set the **top-level** `StatusBarIconNotifierEnabled` to Boolean **true**. In its existing `Rows` array, find the old IT Notices/IT Alerts item in its row's `Items` array and replace that item with:

```xml
<dict>
    <key>Type</key><string>Extension</string>
    <key>Title</key><string>IT Alerts</string>
    <key>ActionType</key><string>App</string>
    <key>Action</key><string>com.cletechguy.noticehub</string>
    <key>Symbol</key><string>bell.badge</string>
    <key>ExtensionID</key><string>noticehub-unread</string>
    <key>OnAppearAction</key><string>/Library/Management/Scripts/noticehub-root3-status.sh</string>
</dict>
```

Use the [example preference payload](../examples/noticehub-supportapp-example.plist) as a merge reference, **not** a replacement for your existing `Rows`; otherwise other tiles may disappear. Do not manage the dynamic Extension values or its `_alert` key in Addigy. Keep the SupportApp privileged helper available for `OnAppearAction` (do not set `DisablePrivilegedHelperTool` to true). No change is required to the NoticeHub branding profile, authenticated queue or CLI path.

The installer with the optional Root3 component embeds the standalone status script, installs it as `root:wheel` with mode `0755` at the profile's path and preserves the existing permissions and unrelated files in `/Library/Management/Scripts`. A root LaunchDaemon publishes from the fixed CLI's current console user count every 30 seconds while awake and when loaded, without the popover. It runs only when the managed device profile has the new Extension and notifier enabled. The callback can refresh the same values immediately when the popover opens. Only the extension's two dynamic keys are written to `/Library/Preferences/nl.root3.support.plist`; no notice content is exposed and the pinned CLI remains unprivileged for the count read. Do not remove scripts from other apps or existing deployments. On uninstall unassign/remove only the managed IT Alerts item as well; the uninstaller does not alter the profile or unrelated SupportApp preferences.

Once approved for the tester Mac, verify the effective keys and installed mode:

```sh
/usr/bin/defaults read "/Library/Managed Preferences/nl.root3.support.plist" StatusBarIconNotifierEnabled
/usr/bin/plutil -extract Rows xml1 -o - "/Library/Managed Preferences/nl.root3.support.plist"
/usr/bin/stat -f '%Su:%Sg %Lp %N' /Library/Management/Scripts/noticehub-root3-status.sh
/usr/bin/defaults read /Library/Preferences/nl.root3.support.plist noticehub-unread_alert
```

With the SupportApp popover closed, generate a test notice; wait up to 30 seconds while the Mac is awake and check that the badge appears. Open the notice without opening the popover (for example, use the native banner), read the last unread item, and check that the badge disappears. Other SupportApp items may independently keep its global badge active. Verify the SupportApp item opens both a cold and warm NoticeHub inbox. If the stored alert value updates but the visual indicator does not, check the effective profile and installed Root3 version rather than restarting Root3 on every update.
