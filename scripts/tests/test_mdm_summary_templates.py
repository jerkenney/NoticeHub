import json
import shlex
import subprocess
import unittest
from unittest.mock import patch

import test_mdm_library as build20


TEMPLATES = build20.TEMPLATES / "0.5.0"
AUTO = {
    "test-notification": "test",
    "general-announcement": "announcement",
    "success-notice": "maintenance-complete",
    "security-advisory": "security",
    "custom-notification": "custom",
}
UUID_PATTERN = r"[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}"


class MDMSummaryTemplatesTests(unittest.TestCase):
    @staticmethod
    def argv(result):
        return json.loads(next(line for line in result.stdout.splitlines() if line.startswith("[")))

    def invoke(self, name, **overrides):
        # GitHub's macOS runners and local Macs exercise the real /usr/bin/uuidgen.
        # Reuse the lightweight helper fixture; no installed queue is touched.
        with patch.object(build20, "TEMPLATES", TEMPLATES):
            return build20.MDMTemplateLibraryTests().invoke(name, **overrides)

    def test_all_standalone_defaults_keep_category_action_and_summary(self):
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
                    argv = self.argv(result)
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
            subprocess.run(["/bin/bash", "-n", templates / "remove-notice.sh"], check=True)
            suite.test_fail_before_helper_when_prerequisites_are_missing()

    def test_blank_summary_keeps_legacy_argument_shape(self):
        with patch.object(build20, "TEMPLATES", build20.TEMPLATES / "0.5.0"):
            result = build20.MDMTemplateLibraryTests().invoke("custom-notification", SUMMARY="")
        self.assertEqual(result.returncode, 0, result.stderr)
        argv = self.argv(result)
        self.assertEqual(len(argv), 8)
        self.assertNotIn("--summary", argv)

    def test_custom_summary_is_passed_as_one_separate_argument(self):
        summary = "Email's delayed; check #updates"
        details = "Initial update\n\nFull details with $HOME and 'quotes'."
        with patch.object(build20, "TEMPLATES", build20.TEMPLATES / "0.5.0"):
            result = build20.MDMTemplateLibraryTests().invoke(
                "custom-notification", TITLE="Email outage", SUMMARY=summary, DETAILS=details)
        self.assertEqual(result.returncode, 0, result.stderr)
        args = self.argv(result)
        self.assertEqual(args[2:4], ["Email outage", details])
        self.assertEqual(args[-2:], ["--summary", summary])

    def test_all_automatic_templates_generate_new_prefixed_ids_and_log_them(self):
        for name, prefix in AUTO.items():
            with self.subTest(name=name):
                first, second = (self.invoke(name) for _ in range(2))
                ids = []
                for result in (first, second):
                    self.assertEqual(result.returncode, 0, result.stderr)
                    _, notice_id, *_ = self.argv(result)
                    self.assertRegex(notice_id, "^" + prefix + "-" + UUID_PATTERN + "$")
                    self.assertIn(f"NoticeHub send ID: {notice_id}\n", result.stdout)
                    self.assertIn("Notification delivery is not confirmed.", result.stdout)
                    ids.append(notice_id)
                self.assertNotEqual(*ids)

    def test_explicit_override_and_incident_lifecycle_target_one_id(self):
        incident = "mail-incident-2027-001"
        send_args = []
        # Edit an automatic template with an explicit ID, then progress
        # through the stable outage/recovery/restoration sequence.
        for name in ("custom-notification", "service-outage",
                     "service-recovering", "service-restored"):
            result = self.invoke(name, notice_id=incident)
            self.assertEqual(result.returncode, 0, result.stderr)
            args = self.argv(result)
            self.assertEqual(args[:2], ["send", incident])
            send_args.append(args)
        self.assertEqual(len({args[2] for args in send_args}), 4)
        for name in ("scheduled-maintenance", "restart-required", "macos-update"):
            first, second = (self.argv(self.invoke(name))[1] for _ in range(2))
            self.assertEqual(first, second)

    def test_remove_requires_an_explicit_id_and_logs_the_exact_value(self):
        for name, options in (("remove-notice", {}), ("custom-notification", {"operation": "remove"})):
            with self.subTest(name=name):
                for value in ("", "  "):
                    missing = self.invoke(name, notice_id=value, **options)
                    self.assertEqual(missing.returncode, 2)
                    self.assertIn("exact ID", missing.stderr)
                    self.assertEqual(missing.stdout, "")
                result = self.invoke(name, notice_id="mail-incident-2027-001", **options)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(self.argv(result), ["remove", "mail-incident-2027-001"])
                self.assertIn("NoticeHub remove ID: mail-incident-2027-001", result.stdout)
                self.assertIn("Removal submitted", result.stdout)

    def test_helper_errors_do_not_claim_success(self):
        for name, opts in (("test-notification", {}), ("remove-notice", {"notice_id": "sample-001"})):
            result = self.invoke(name, exit_code=43, **opts)
            self.assertEqual(result.returncode, 43)
            self.assertNotIn("submitted", result.stdout.lower())
            self.assertIn("ID:", result.stdout)

    def test_uuidgen_failure_does_not_submit(self):
        # Exercise the actual failure branch without changing the system uuidgen.
        script = (TEMPLATES / "test-notification.sh").read_text()
        script = script.replace("helper='/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli'",
                                "helper='/usr/bin/false'")
        self.assertNotIn('/Library/', script)
        script = script.replace('[[ -x "$helper" ]]', 'true', 1)
        script = script.replace('[[ $EUID -eq 0 ]]', 'true', 1)
        for generator in ("/usr/bin/false", "echo not-a-uuid"):
            result = subprocess.run(["/bin/bash"], input=script.replace(
                "$(/usr/bin/uuidgen)", "$(" + generator + ")", 1),
                text=True, capture_output=True)
            self.assertEqual(result.returncode, 6)
            self.assertIn("nothing was submitted", result.stderr)
            self.assertEqual(result.stdout, "")

    def test_id_boundaries_before_logging_or_submission(self):
        for name in [*build20.EXPECTED, "remove-notice"]:
            for value in ["a" * 129, "two words", "line\nbreak", "é", "bad/id",
                          "noticehub.local.managed-updates"]:
                with self.subTest(name=name, value=value):
                    result = self.invoke(name, notice_id=value)
                    self.assertEqual(result.returncode, 2)
                    self.assertEqual(result.stdout, "")
                    self.assertNotIn(value, result.stderr)
            valid = "Az0._-" + "a" * 122
            result = self.invoke(name, notice_id=valid)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(self.argv(result)[1], valid)

    def test_documented_apostrophe(self):
        example = next(line for line in (TEMPLATES / "README.md").read_text().splitlines()
                       if line.startswith("TITLE='Today"))
        self.assertEqual(shlex.split(example), ["TITLE=Today's update"])
