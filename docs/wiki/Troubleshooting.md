# Troubleshooting and diagnostic commands

**No banner:** Confirm user session, System Settings → Notifications → NoticeHub, Focus, and the LaunchAgent. Re-send using a fresh harmless test ID after enabling permissions. A queue success is not a banner receipt.

```sh
/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "/Applications/NoticeHub.app/Contents/Info.plist"
codesign --verify --strict "/Applications/NoticeHub.app"
codesign --verify --strict /Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli
launchctl print "gui/$(id -u)/com.cletechguy.noticehub.agent"
ls -ldeO /Library/NoticeHub /Library/NoticeHub/com.cletechguy.noticehub /Library/NoticeHub/com.cletechguy.noticehub/Queue
log show --last 20m --predicate 'subsystem == "com.cletechguy.noticehub"' --style compact
```

Run the agent command in the active user's Terminal. A checkout app or expanded package is not the installed app. Never repair a queue error by globally loosening directory permissions or removing shared ACLs.

**Badge missing or stuck:** Follow the [SupportApp checks](SupportApp.md), compare `noticehub-cli unread-count` run as the logged-in user, and inspect the job with `sudo launchctl print system/com.cletechguy.noticehub.root3-status`. Other Root3 items may independently light the global badge. Confirm correct ID, forced profile, Root3 version, script permissions and a clean launch. Do not repeatedly restart Root3 as a workaround.

**Settings missing:** Expected for standard users without a forced override. Confirm correct app domain and Boolean type. **App menu not focused:** Record macOS version, cold/warm state, and whether opened via SupportApp or notification. Confirm the expected build, then exercise the [test installation walkthrough](Installation.md). **No update data:** distinguish an available empty database from read failure. Collect only the relevant output; redact personal paths, messages and profile details before sharing.
