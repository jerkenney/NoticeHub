# Contributing to NoticeHub

Use a test Mac and fictional notices. Report the NoticeHub version and build, macOS version, architecture, expected behavior and a short reproduction. Redact device names, user names, client notice content and internal paths before sharing logs. Do not attach credentials, signing keys, managed profiles from a client, or a live MDM database.

Run the regression suites before proposing a change:

```sh
swift test
python3 -m unittest discover -s scripts/tests -v
```

For changes touching installation, packaging or branding, include an isolated builder check. Do not run installers, MDM scripts, or uninstallation against a production device as a test. Preserve deployed bundle IDs and helper paths; describe any identity migration and its effect on notification permissions and history.

Notice input is untrusted. Add new actions only as reviewed, predefined platform behaviors. Do not introduce arbitrary command, path or URL execution. See the [security policy](SECURITY.md) to report a vulnerability privately.
