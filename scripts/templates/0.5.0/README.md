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
