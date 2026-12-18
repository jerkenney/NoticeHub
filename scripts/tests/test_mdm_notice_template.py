"""Exercise the reusable MDM template without root or the installed helper."""
import json
from pathlib import Path
import shlex
import subprocess
import sys
import tempfile
import unittest


TEMPLATE = Path(__file__).resolve().parents[1] / "mdm-notice-template.sh"


class MDMNoticeTemplateTests(unittest.TestCase):
    def invoke(self, **overrides):
        with tempfile.TemporaryDirectory() as directory:
            helper = Path(directory) / "noticehub-cli"
            helper.write_text("#!/bin/bash\nexec " + shlex.quote(sys.executable)
                              + " -c 'import json,sys; print(json.dumps(sys.argv[1:]))' \"$@\"\n")
            helper.chmod(0o700)
            text = TEMPLATE.read_text().replace("[[ $EUID -eq 0 ]]", "true", 1)
            values = {"helper": str(helper), **overrides}
            for name, value in values.items():
                lines = text.splitlines(keepends=True)
                index, = [i for i, line in enumerate(lines) if line.startswith(name + "=")]
                lines[index] = name + "=" + shlex.quote(value) + "\n"
                text = "".join(lines)
            return subprocess.run(["/bin/bash"], input=text, text=True, capture_output=True, check=False)

    def test_default_notice_omits_blank_metadata(self):
        result = self.invoke()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout), [
            "send", "pilot-maintenance-001", "Scheduled Wi-Fi maintenance",
            "Wi-Fi may briefly disconnect during the maintenance window.",
            "info", "acknowledge", "--category", "maintenance",
        ])

    def test_text_and_optional_values_remain_individual_arguments(self):
        body = "First line\nSecond line with 'quotes' and $HOME"
        result = self.invoke(title="An IT notice", message=body, deadline="2027-01-15T19:00:00-05:00",
                             duration_minutes="15", show_severity="true")
        self.assertEqual(result.returncode, 0, result.stderr)
        args = json.loads(result.stdout)
        self.assertEqual(args[2:4], ["An IT notice", body])
        self.assertEqual(args[-5:], ["--due", "2027-01-15T19:00:00-05:00", "--minutes", "15", "--show-severity"])

    def test_remove_only_passes_the_id(self):
        result = self.invoke(operation="remove", notice_id="test-remove")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout), ["remove", "test-remove"])

    def test_unknown_operation_and_flag_value_do_not_call_helper(self):
        for overrides in ({"operation": "resolve"}, {"show_severity": "maybe"}):
            with self.subTest(overrides=overrides):
                result = self.invoke(**overrides)
                self.assertEqual(result.returncode, 2)
                self.assertEqual(result.stdout, "")
