# Addigy managed application updates

[See the build 20 managed-update detail with fictional fixture data](../screenshots/graphite-light.png).

NoticeHub reads Addigy's Prebuilt Apps SQLite state read-only, using the signed-in user, with scheduled checks at **9 a.m. and 1 p.m. local time**. While the session is eligible, checks can send at most one aggregate reminder per day; there is no after-hours catch-up. Opening the inbox refreshes silently. No MDM wrapper or special helper command is required.

One rolling Software Updates row lists pending apps and opens **Addigy Self Service**. Opening Self Service does not install or confirm completion. A successful empty read resolves the row and removes it from the unread count. Failure keeps history and shows unavailable, not zero. An accepted reminder can make a previously read pending row unread again. Explicit notification permission rejection leaves the next distinct daily slot eligible; ambiguous errors retain the claim.

**Live pending-update validation is outstanding.** The isolated temporary SQLite fixture passed; it checks pending names, slot timing, deduplication, next-day unread, failure, and empty resolution. Do not edit Addigy's live database. On the approved tester, use an actual assigned test update and verify the native reminder, exact notice, app list, absence of a second banner, Self Service handoff, later resolution and Root3 badge clearing. If no eligible update is pending, defer the live check.
