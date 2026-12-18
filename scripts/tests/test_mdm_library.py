"""Exercise every standalone template against a mock build 20 helper."""
import json
import re
import shlex
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TEMPLATES = Path(__file__).resolve().parents[1] / "templates"
EXPECTED = {
    "test-notification": ("general", "info", "acknowledge"),
    "service-outage": ("systemDown", "urgent", "acknowledge"),
    "service-recovering": ("systemUp", "warning", "acknowledge"),
    "service-restored": ("systemUp", "info", "acknowledge"),
    "scheduled-maintenance": ("maintenance", "info", "acknowledge"),
    "restart-required": ("restart", "warning", "acknowledge"),
    "macos-update": ("update", "warning", "softwareUpdate"),
    "security-advisory": ("security", "urgent", "acknowledge"),
    "general-announcement": ("general", "info", "acknowledge"),
    "success-notice": ("success", "info", "acknowledge"),
    "custom-notification": ("general", "info", "acknowledge"),
}


class MDMTemplateLibraryTests(unittest.TestCase):
    def invoke(self, name, *, exit_code=0, missing=False, is_root=True, **overrides):
        with tempfile.TemporaryDirectory() as directory:
            helper = Path(directory) / "mock helper"
            if not missing:
                helper.write_text("#!/bin/bash\n" + shlex.quote(sys.executable)
                                  + " -c 'import json,sys; print(json.dumps(sys.argv[1:]))' \"$@\"\n"
                                  + f"exit {exit_code}\n")
                helper.chmod(0o700)
            text = (TEMPLATES / f"{name}.sh").read_text()
            text = text.replace("[[ $EUID -eq 0 ]]", "true" if is_root else "false", 1)
            for key, value in {"helper": str(helper), **overrides}.items():
                text, count = re.subn(rf"^{key}=.*$", lambda _: f"{key}={shlex.quote(value)}",
                                      text, flags=re.M)
                self.assertEqual(count, 1, key)
            return subprocess.run(["/bin/bash"], input=text, text=True, capture_output=True)

    def test_scripts_parse_and_default_commands_are_build20_compatible(self):
        self.assertEqual({p.stem for p in TEMPLATES.glob("*.sh")}, {*EXPECTED, "remove-notice"})
        incident_ids = set()
        for name, (category, severity, action) in EXPECTED.items():
            with self.subTest(name=name):
                subprocess.run(["/bin/bash", "-n", TEMPLATES / f"{name}.sh"], check=True)
                result = self.invoke(name)
                self.assertEqual(result.returncode, 0, result.stderr)
                argv = json.loads(result.stdout)
                self.assertEqual(len(argv), 8)
                self.assertEqual(argv[0], "send")
                self.assertTrue(all(argv[1:4]))
                self.assertEqual(argv[4:], [severity, action, "--category", category])
                if name.startswith("service-"):
                    incident_ids.add(argv[1])
        self.assertEqual(len(incident_ids), 1)

    def test_quoted_body_and_optional_flags(self):
        body = "Line one\nLine two with 'quotes' and $(not-run)"
        due = "2027-01-15T19:00:00-05:00"
        result = self.invoke("custom-notification", message=body, deadline=due,
                             duration_minutes="25", show_severity="true")
        self.assertEqual(result.returncode, 0, result.stderr)
        argv = json.loads(result.stdout)
        self.assertEqual(argv[3], body)
        self.assertEqual(argv[-5:], ["--due", due, "--minutes", "25", "--show-severity"])

    def test_remove_and_preserve_helper_exit_code(self):
        subprocess.run(["/bin/bash", "-n", TEMPLATES / "remove-notice.sh"], check=True)
        result = self.invoke("remove-notice", exit_code=43)
        self.assertEqual(result.returncode, 43)
        self.assertEqual(json.loads(result.stdout), ["remove", "noticehub-test-001"])
        self.assertEqual(self.invoke("test-notification", exit_code=38).returncode, 38)

    def test_fail_before_helper_when_prerequisites_are_missing(self):
        for overrides, code in [({"missing": True}, 5), ({"is_root": False}, 4),
                                ({"show_severity": "maybe"}, 2)]:
            with self.subTest(overrides=overrides):
                result = self.invoke("test-notification", **overrides)
                self.assertEqual(result.returncode, code)
                self.assertEqual(result.stdout, "")
