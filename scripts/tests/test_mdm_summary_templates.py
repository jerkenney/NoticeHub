import json
import unittest
from unittest.mock import patch

import test_mdm_library as build20


class MDMSummaryTemplatesTests(unittest.TestCase):
    def test_base_argument_compatibility_and_bash_syntax(self):
        with patch.object(build20, "TEMPLATES", build20.TEMPLATES / "0.5.0"):
            build20.MDMTemplateLibraryTests().test_scripts_parse_and_default_commands_are_build20_compatible()
            build20.MDMTemplateLibraryTests().test_remove_and_preserve_helper_exit_code()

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
