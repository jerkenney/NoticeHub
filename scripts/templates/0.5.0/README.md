# NoticeHub 0.5.0 notification templates

These templates require NoticeHub 0.5.0 or newer. For build 20, use the
[build 20 collection](../README.md).

Set `TITLE` to a short heading, `SUMMARY` to one concise sentence for the macOS
banner, and `DETAILS` to the full notice for the inbox. Leave `SUMMARY` empty to
use `DETAILS` in both places. Native notification display remains subject to
macOS notification settings, Focus and the available display space. Examples ship with editable short summaries and longer details. Severity subtitles are hidden by default; changing the severity value alone does not show a subtitle.

To use multiline details, include literal line breaks in the quoted assignment:

```bash
TITLE='Email service disruption'
SUMMARY='Email delivery may be delayed.'
DETAILS='Some users may experience delayed mail between 9 and 11 a.m.

Our IT team is investigating. Check back here for updates.'
```

These fields are Bash strings. Keep the single quotes so dollar signs and
backticks stay literal. For an apostrophe, close the quote, insert a backslash
and apostrophe, then reopen the quote. For example, this displays `Today's update`.

```bash
TITLE='Today'\''s update'
```

Leave an unused summary exactly empty (`SUMMARY=''`). A supplied summary must
contain visible text, fit within 200 characters and 800 UTF-8 bytes, and avoid
a leading `--`. Check edits with `/bin/bash -n your-template.sh` before use.
Syntax checks do not verify the displayed message.

## Do I need to set an ID?

Explicit IDs are case-sensitive. Use 1–128 ASCII letters, digits, dots,
underscores or hyphens. Spaces and line breaks are invalid. NoticeHub reserves
`noticehub.local.managed-updates` for its own updates. The templates reject
invalid IDs before logging the value or calling the helper.


| What you're sending | What to do |
| --- | --- |
| Test, general announcement, maintenance complete, security advisory, or custom notice | Leave `notice_id=''`. Edit only `TITLE`, `SUMMARY` and `DETAILS` for routine sends. |
| Outage, recovery, restoration, scheduled maintenance, restart, or macOS update | Set a stable ID for the incident or event. Keep the same ID for follow-up edits; pick a new ID for an unrelated event. Sample IDs are examples, not fleet-wide defaults to reuse forever. |
| Removal | Set a nonblank ID exactly as shown in the original send log. Blank IDs are rejected. |

A blank send ID calls macOS's `/usr/bin/uuidgen` on the **target Mac** and adds
a type prefix, such as `announcement-<UUID>`. Every execution makes a new ID,
even for the same message. These IDs differ between Macs because each Mac
runs the script independently. To update or remove a notice on multiple Macs
with a single job, set the **same explicit ID** on the original send and all
follow-up jobs, and keep the intended device scope.

### Update, resolve, or remove a notice

- **Update a maintenance notice:** set `notice_id='office-wifi-2027-01-15'`
  on the original send and the amended send. Change the relevant text. NoticeHub
  updates the same inbox entry on each targeted Mac.
- **Outage → recovery → restoration:** set `notice_id='mail-incident-2027-001'`
  in all three service templates. Run outage first, then recovering, then
  restored only when the status changes. Each new state replaces the previous
  one in that incident's inbox entry. Use a new ID for the next incident.
- **Remove:** copy the logged ID into `notice_id` in `remove-notice.sh` and
  run it on the intended devices. For an automatically generated ID, use the
  exact ID from that Mac's execution log.
- **Avoid repeat pop-ups:** use on-demand or one-time execution for routine
  notices. A recurring job with a blank ID creates a fresh notice every time.
  If recurring execution is required, gate it on an actual event or state
  change and set a stable explicit ID. Identical notices with the same ID are
  suppressed while pending or already delivered and retained, but changed
  content is an update and may alert again. A stable ID is not a scheduler.

The execution log prints the final ID. A successful script exit means the
request was submitted to the local queue, **not** that macOS showed a banner or
a person received or read it. Verify the banner or Notification Center and the
NoticeHub inbox on the pilot before widening scope.
