# Architecture and trust boundary

```text
Addigy or Jamf script (root)
  -> /Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli (root)
  -> root-owned Queue/<console UID>/<sequence>-<UUID>.json
  -> LaunchAgent (that user's Aqua session, --agent)
  -> NoticeHub -> UserNotifications -> fixed action handler
```

## Authentication

The old URL handler and bundle URL registration are removed. There is no network listener, shared secret, arbitrary URL input, or user-writable command inbox. Local authentication relies on macOS filesystem ownership. The helper requires real and effective UID 0. The app opens each ancestor of the fixed queue with descriptor-relative `openat`, `O_NOFOLLOW` and directory checks. It requires root ownership, no group/world writes, and no extended ACL on every directory below `/` and every command file. Files must be regular with exactly one hard link. Reads are bounded and use `O_NONBLOCK` so a hostile FIFO cannot hang a read. The app uses the verified open file descriptor, rather than checking a path and reopening it.

The root helper uses an exclusive nonblocking lock, a persistent increasing sequence, exclusive temporary creation, fsync, and atomic rename. Concurrent submitters fail rather than interleave; retry a failure through MDM. Every envelope has its own schema version, UUID, target UID, sequence, creation time and a maximum five-minute lifetime. Both envelope and command are bounded and validated. Filenames must match their envelope. A malformed or unsafe queue fails closed. Root manages pruning of expired entries on subsequent submissions; at most 128 unexpired entries per user are permitted. Expired entries may remain on disk until another submission or uninstall, but are never delivered.

Authentication proves **root authored the command**, not that it specifically came from Addigy. A local administrator who obtains root can submit or change commands. A compromised root account is outside this boundary. A standard user cannot enqueue an alert. Developer ID signatures establish the publisher of distributed binaries; they do not authenticate individual queue messages. The app performs no privileged actions and never launches alert-supplied paths or commands.

Queue directories are 0755 and files 0644. Other local users can read message contents. This is an integrity/authenticity design, not confidential storage; keep client secrets, credentials and sensitive content out of messages. Addigy scripts, command arguments, queue files and lock-screen previews can expose the text.

## Sessions, delivery and replay

The helper targets only `/dev/console`'s eligible owner (UID >= 500, excluding Setup Assistant), checks that owner again before publishing, and calls only the fixed `launchctl kickstart gui/<uid>/com.cletechguy.noticehub.agent` service. It does not execute an app as root or use `sudo -u` for the helper. The installed LaunchAgent starts at login and polls every two seconds. It only consumes while its user owns the console. With nobody logged in, the helper exits 3 and writes no command.

The app serializes queue requests and local test requests. It maintains a per-user sequence watermark in preferences to suppress rereading consumed entries. This watermark is user-writable and is not a tamper-resistant audit log: the user can suppress delivery or replay an existing unexpired root-authored message by resetting preferences. A crash around watermark persistence and notification submission can lose or repeat a request. There is no exactly-once guarantee. Switching users or logging out during delivery is a required pilot case; macOS may still display a notification submitted immediately before a switch. Locking does not change the console owner; Focus and notification settings control presentation.

Same alert ID and identical canonical payload suppresses duplicates while pending/delivered; changed content replaces it. Remove targets that ID's pending and delivered entries. After dismissal or removal, a new root command may show the same alert again. Removal and replacement are not atomic with macOS submission. An unauthorized user session consumes a command with a visible local error; enabling notifications later requires resending. Queue success is not proof of submission, banner visibility, user acknowledgment or action completion.

## Safe actions and future platforms

`AlertCore` defines bounded commands, IDs, severity and the closed action enum. `AlertTransport` owns the macOS root-owned queue and envelope. The app target owns AppKit, permissions, UserNotifications and the fixed handlers. `acknowledge` records only local UI status; `softwareUpdate` opens a compiled-in System Settings URL and does not install anything. In the review build, notification-body clicks open the exact notice in history when available. Old URL-encoded notification action payloads are rejected.

A future iOS app can reuse AlertCore but requires its own APNs transport and supported action mappings. Provider credentials belong on a server, never in a client. A management API needs authentication, tenant authorization, expiry, rate limits and auditable delivery states; none is included here.

## Organization branding

`OrganizationBranding` contains a Foundation-only versioned profile and field/size validation. `BrandingSupport` owns macOS image validation, bounded file reads, local persistence, managed-file precedence and the AppKit editor. AlertCore remains independent of UI and transport. Profiles contain inline normalized PNG data, never executable handlers or arbitrary remote image locations.

The app loads managed organization.json from the verified root-owned installation directory before considering its user-local profile. Invalid managed settings remain locked and display neutral branding. Root-only alert authentication is unaffected by editable local branding; on managed devices deploy a root-owned organization profile to prevent local brand overrides. Neither branding mode authenticates a company externally or grants permission to deliver notifications.

Managed configuration profiles force the single `OrganizationBranding` Data preference in `com.cletechguy.noticehub`. The reader checks forced status through CoreFoundation and validates the same bounded schema/image data as JSON import. Invalid forced data fails closed; unforced values are ignored. MDM preferences precede the compatibility managed file, which precedes local JSON. AlertCore and action handlers remain unchanged.

Notifications have no message image attachment. The local inbox logo is independent of the signed notification icon. Identity artwork is converted into ICNS before signing. The branded builder creates isolated source workspaces and substitutes validated product literals across app, CLI, queue, installer, uninstaller and MDM exports. External brands receive unique namespace paths and deterministic profile UUIDs; custom builds must use their own generated identities. Alert-supplied data never controls these build-time values.

## IT Notices history

The per-user app records validated, current-session sends in a local history before
requesting banner delivery. That is an inbox, not proof of delivery or an audit
trail. The newest 50 entries are kept; the app uses a private per-user directory
under Application Support. Keep message text nonsensitive. Dismissing a system
banner does not open, acknowledge, or delete a history entry. An explicit remove
command retracts the matching history row; a changed payload with the same ID
replaces the old row. An old banner cannot mark a replacement read or invoke Software Update for it.

An intentional app open shows history. View Details and a banner click select
the exact recorded request. NoticeHub uses a foreground activation policy while
its windows are open and returns to accessory mode after the last window closes.
Opening the inbox can request notification permission on first use. Local administrators have Settings access by default. A forced
`ShowNotificationSetup` preference overrides that default for either account type. Existing Software Update and local acknowledgment actions remain
separate and do not imply completion. For installed-pilot checks, see [Troubleshooting](Troubleshooting.md).

### Lifecycle and managed updates (0.4.9)

`NoticeHistory` owns the three independent timestamps. Opening a notice records
Read; acknowledging records local receipt (and Read if needed); a successful
empty Addigy database read records Resolved on an existing managed-update row.
Resolution neither invents a read/acknowledgment nor counts toward the unread
badge. History v1 remains readable: old entries without a resolution timestamp
default to unresolved. Resolved rows appear in All and Resolved with subdued
artwork; the existing 50-entry cap and same-ID replacement model remain.
A later pending list reopens the one rolling Software Updates row rather than
creating a second copy. General IT notices are not auto-resolved by a deadline,
dismissal, acknowledgment, or a separately sent System Up notice.

Both scheduled checks and the inbox's Refresh use one read-only SQLite read
path and one lifecycle transition. Errors are unavailable, not empty. The
scheduler checks the active user's local 9 a.m.–1 p.m. and 1–5 p.m. windows
(start, next poll, or wake); no catch-up after 5 p.m. It records a per-slot
check and claims the day before attempting banner delivery, at most once per
user per local day. An explicit macOS notification-permission rejection
releases the daily claim, but not the check window, so the next scheduled
window can try if permission has been restored. Other errors or a process
exit in flight preserve the claim. Inbox opening and manual Refresh are
silent. A request accepted by macOS makes the same pending row unread again
if it was previously read, unless it was viewed during submission or the row
resolved or reopened in the meantime. A pending row already unread still
counts only once. NoticeHub and the Root3 helper read the same unread
projection; the packaged Root3 status job refreshes it independently of popover opens. The database is optional:
the main notices flow still works on Macs without Addigy.

Root3 Support is the only persistent status item for this integration. Launching
NoticeHub goes to the inbox; notification responses can open a specific notice.
AppKit registers the application menu during launch, promotes the accessory
process before presenting the inbox, and uses the activation event to finish
key-window selection. The notification’s View Details and View Updates actions
request foreground activation from macOS. Closing the last NoticeHub window
restores the accessory role without stopping delivery. Settings are a separate,
policy-gated window. Old branding profiles still load; their retired
`menuBarIcon` value is ignored. The Graphite palette, inbox logo and
signed/notification icons are unchanged. Mobile work is deferred.
