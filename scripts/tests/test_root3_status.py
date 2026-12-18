"""Exercise the real publication script with stubbed console and preferences."""
import os
from pathlib import Path
import plistlib
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
IDENTIFIER = "noticehub-unread"
SCRIPT = "/Library/Management/Scripts/noticehub-root3-status.sh"


class Root3StatusTests(unittest.TestCase):
    def run_status(self, count, *, uid="502", after="502", value="", alert="", error=False):
        source = (ROOT / "scripts/noticehub-root3-status.sh").read_text()
        # Privilege/locking are fixed in production. Isolate this test's post-lock
        # logic; absolute command substitutions are stubs, no live prefs or CLI.
        with tempfile.TemporaryDirectory() as directory:
            d = Path(directory)
            stubs = {
                "stat": """if [[ -f "$CASE/seen" ]]; then echo "$AFTER"; else
    : > "$CASE/seen"; echo "$UID_BEFORE"; fi""",
                "sudo": """printf '%s\n' "$*" > "$CASE/invocation"
[[ "$FAIL" == 0 ]] || exit 5
echo "$COUNT" """,
                "defaults": """if [[ "$1" == read ]]; then
    case "$3" in *_alert) echo "$ALERT";; *) echo "$VALUE";; esac
else
    printf '%s\n' "$3 $4 $5" >> "$CASE/writes"
fi""",
            }
            for command, template in stubs.items():
                stub = d / command
                stub.write_text("#!/bin/bash\n" + template + "\n")
                stub.chmod(0o755)
                source = source.replace("/usr/bin/" + command, str(stub))
            source = source.replace('[[ $EUID -eq 0 ]] || exit 4', ':')
            result = subprocess.run(["/bin/bash", "-c", source, "test", "--locked"],
                                    env=dict(os.environ, CASE=directory, AFTER=after,
                                             UID_BEFORE=uid, COUNT=str(count), VALUE=value,
                                             ALERT=alert, FAIL=str(int(error))), capture_output=True,
                                    text=True, check=True)
            return [(d / name).read_text() if (d / name).exists() else ""
                    for name in ("writes", "invocation")]

    def test_new_notice_and_console_user(self):
        writes, invocation = self.run_status(2)
        self.assertEqual(writes, f"{IDENTIFIER} -string 2 unread\n{IDENTIFIER}_alert -bool true\n")
        self.assertEqual(invocation, "-n -H -u #502 -- /Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli unread-count\n")

    def test_last_read_clears_badge(self):
        writes, _ = self.run_status(0, value="1 unread", alert="1")
        self.assertIn(f"{IDENTIFIER}_alert -bool false", writes)

    def test_no_redundant_writes(self):
        self.assertEqual(self.run_status(2, value="2 unread", alert="1")[0], "")

    def test_read_failure_not_mislabeled_as_empty(self):
        for kwargs in ({}, {"error": True}):
            with self.subTest(kwargs=kwargs):
                self.assertIn("Notice status unavailable", self.run_status("bogus", **kwargs)[0])

    def test_switching_users_disallows_stale_result(self):
        self.assertEqual(self.run_status(2, after="503")[0], "")

    def test_no_eligible_user_does_not_read_history(self):
        writes, invocation = self.run_status(2, uid="0", after="0")
        self.assertIn("Open notices", writes)
        self.assertIn("-bool false", writes)
        self.assertEqual(invocation, "")

    def test_standalone_profile_example(self):
        profile = plistlib.loads((ROOT / "docs/examples/noticehub-supportapp-example.plist").read_bytes())
        self.assertIs(profile["StatusBarIconNotifierEnabled"], True)
        self.assertEqual(profile["Rows"][0]["Items"][0], {
            "Type": "Extension", "Title": "IT Alerts", "ActionType": "App",
            "Action": "com.cletechguy.noticehub", "Symbol": "bell.badge",
            "ExtensionID": "noticehub-unread",
            "OnAppearAction": "/Library/Management/Scripts/noticehub-root3-status.sh"})

    def test_daemon_and_installer_paths_match(self):
        daemon = plistlib.loads((ROOT / "Resources/com.cletechguy.noticehub.root3-status.plist").read_bytes())
        self.assertEqual(daemon["ProgramArguments"], [SCRIPT, "--background"])
        self.assertTrue(daemon["RunAtLoad"])
        self.assertEqual(daemon["StartInterval"], 30)
        postinstall = (ROOT / "packaging/scripts/root3-postinstall").read_text()
        self.assertIn('install -S -o root -g wheel -m 0755', postinstall)
        self.assertIn('if [[ ! -d "$dir" ]]', postinstall)
        self.assertIn(SCRIPT, postinstall)
