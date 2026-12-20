import json
import unittest
from unittest.mock import patch

import test_mdm_library as build20


class MDMSummaryTemplatesTests(unittest.TestCase):
    def test_all_standalone_defaults_keep_category_action_and_summary(self):
        import subprocess
        templates = build20.TEMPLATES / "0.5.0"
        self.assertEqual({p.stem for p in templates.glob("*.sh")},
                         {*build20.EXPECTED, "remove-notice"})
        with patch.object(build20, "TEMPLATES", templates):
            suite = build20.MDMTemplateLibraryTests()
            incident_ids = set()
            for name, (category, severity, action) in build20.EXPECTED.items():
                with self.subTest(name=name):
                    subprocess.run(["/bin/bash", "-n", templates / f"{name}.sh"], check=True)
                    result = suite.invoke(name)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    argv = json.loads(result.stdout)
                    self.assertEqual(len(argv), 10)
                    self.assertEqual(argv[0], "send")
                    self.assertTrue(all(argv[1:4]))
                    self.assertEqual(argv[4:9], [severity, action, "--category", category, "--summary"])
                    self.assertTrue(argv[9].strip())
                    self.assertLessEqual(len(argv[9]), 200)
                    self.assertLessEqual(len(argv[9].encode("utf-8")), 800)
                    self.assertNotEqual(argv[3], argv[9])
                    self.assertNotIn("--show-severity", argv)
                    if name.startswith("service-"):
                        incident_ids.add(argv[1])
            self.assertEqual(len(incident_ids), 1)
            suite.test_remove_and_preserve_helper_exit_code()
            suite.test_fail_before_helper_when_prerequisites_are_missing()

    def test_blank_summary_keeps_legacy_argument_shape(self):
        with patch.object(build20, "TEMPLATES", build20.TEMPLATES / "0.5.0"):
            result = build20.MDMTemplateLibraryTests().invoke("custom-notification", SUMMARY="")
        self.assertEqual(result.returncode, 0, result.stderr)
        argv = json.loads(result.stdout)
        self.assertEqual(len(argv), 8)
        self.assertNotIn("--summary", argv)

    def test_custom_summary_is_passed_as_one_separate_argument(self):
        summary = "Email's delayed; check #updates"
        details = "Initial update\n\nFull details with $HOME and 'quotes'."
        with patch.object(build20, "TEMPLATES", build20.TEMPLATES / "0.5.0"):
            result = build20.MDMTemplateLibraryTests().invoke(
                "custom-notification", TITLE="Email outage", SUMMARY=summary, DETAILS=details)
        self.assertEqual(result.returncode, 0, result.stderr)
        args = json.loads(result.stdout)
        self.assertEqual(args[2:4], ["Email outage", details])
        self.assertEqual(args[-2:], ["--summary", summary])
