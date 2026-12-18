"""Run the real signature guard with fixture files and a stub verifier; never install."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class DistributionGuardTests(unittest.TestCase):
    def run_guard(self, filename, status):
        script = (ROOT / filename).read_text()
        marker = 'current="/Applications/NoticeHub.app"'
        block = marker + script.split(marker, 1)[1].split("\nfi", 1)[0] + "\nfi"
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            app = home / "NoticeHub.app"
            app.mkdir()
            codesign = home / "codesign"
            codesign.write_text('#!/bin/bash\nprintf "%s\\n" "$*"\nexit "$VERIFY_STATUS"\n')
            codesign.chmod(0o755)
            block = block.replace("/Applications/NoticeHub.app", str(app)).replace("/usr/bin/codesign", str(codesign))
            return subprocess.run(["/bin/bash", "-c", "set -euo pipefail\n" + block + "\necho safe-to-continue"],
                                  env=dict(os.environ, VERIFY_STATUS=str(status)), text=True, capture_output=True)

    def test_foreign_application_rejected_before_install_or_uninstall(self):
        for filename in ("packaging/scripts/preinstall", "scripts/uninstall.sh"):
            with self.subTest(filename=filename):
                result = self.run_guard(filename, 1)
                self.assertNotEqual(result.returncode, 0)
                self.assertNotIn("safe-to-continue", result.stdout)
                self.assertIn('and identifier "com.cletechguy.noticehub"', result.stdout)
                self.assertIn('certificate leaf[subject.OU] = "UNSETTEAM0"', result.stdout)

    def test_matching_signed_application_may_proceed(self):
        for filename in ("packaging/scripts/preinstall", "scripts/uninstall.sh"):
            with self.subTest(filename=filename):
                result = self.run_guard(filename, 0)
                self.assertEqual(result.returncode, 0)
                self.assertIn("safe-to-continue", result.stdout)
