import importlib.util
import json
from pathlib import Path
import plistlib
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("builder", Path(__file__).resolve().parents[1] / "build-branded.py")
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)

class BuilderTests(unittest.TestCase):
    def setUp(self):
        self.config = dict(app_name="Example Alerts", bundle_id="org.example.alerts", team_id="ABCDE12345",
                           icon=str(builder.ROOT / "Resources/NoticeHub-icon.png"))

    def test_rejects_injection_traversal_unknown_keys_and_reserved_identity(self):
        for field, value in [("app_name", 'Bad$(id)'), ("app_name", '../Bad'), ("app_name", 'Bad"App'),
                             ("bundle_id", 'org.example.bad/../'), ("team_id", 'not-a-team'),
                             ("managed_root", "/Library/../Unsafe"), ("root3_extension", "dots.fail"),
                             ("root3_script", "../unsafe.sh"), ("app_executable", "bad path")]:
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                builder.validate(dict(self.config, **{field:value}), builder.ROOT)
        with self.assertRaises(ValueError):
            builder.validate(dict(self.config, password="secret"), builder.ROOT)

    def test_external_brand_is_isolated_and_paths_agree(self):
        icon = builder.validate(self.config, builder.ROOT)
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / 'brand'
            manifest = builder.prepare(self.config, icon, out)
            info = plistlib.loads((out/'Resources/Info.plist').read_bytes())
            self.assertEqual(info['CFBundleIdentifier'], self.config['bundle_id'])
            self.assertEqual(info['CFBundleName'], self.config['app_name'])
            self.assertEqual(info['CFBundleExecutable'], 'noticehub-app')
            self.assertIn('.executable(name: "noticehub-app",', (out/'Package.swift').read_text())
            self.assertIn('$bin/noticehub-app', (out/'scripts/build-app.sh').read_text())
            agent = plistlib.loads((out/'Resources/org.example.alerts.agent.plist').read_bytes())
            self.assertEqual(agent['ProgramArguments'][0], '/Applications/Example Alerts.app/Contents/MacOS/noticehub-app')
            self.assertEqual(manifest['helper_path'], '/Library/NoticeHub/org.example.alerts/noticehub-cli')
            verifier = (out / "scripts/verify_payloads.py").read_text()
            self.assertIn("./Example Alerts.app", verifier)
            self.assertIn("./org.example.alerts.agent.plist", verifier)
            self.assertIn("python3 scripts/verify_payloads.py", (out / "scripts/build-pkg.sh").read_text())
            template = (out/'scripts/mdm-notice-template.sh').read_text()
            self.assertIn("helper='" + manifest['helper_path'] + "'", template)
            pre = (out/'packaging/scripts/preinstall').read_text()
            self.assertIn('ABCDE12345', pre)
            self.assertIn('org.example.alerts', pre)
            self.assertFalse((out/'.git').exists())
            self.assertFalse((out/'AGENTS.md').exists())
            self.assertFalse((out/'branding/local').exists())
            with self.assertRaises(FileExistsError):
                builder.prepare(self.config, icon, out)

    def test_matching_identity_is_required_for_install_and_uninstall(self):
        config = dict(self.config, app_name="NoticeHub", bundle_id=builder.DEFAULT_BUNDLE)
        icon = builder.validate(config, builder.ROOT)
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "identity"
            manifest = builder.prepare(config, icon, out)
            self.assertEqual(manifest["helper_path"], "/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli")
            for name in ("packaging/scripts/preinstall", "scripts/uninstall.sh"):
                source = (out / name).read_text()
                self.assertIn('certificate leaf[subject.OU] = "ABCDE12345" and identifier "com.cletechguy.noticehub"', source)
                self.assertIn('current="/Applications/NoticeHub.app"', source)
                self.assertNotIn("UNSETTEAM0", source)

    def test_standalone_root3_integration_is_opt_in_and_namespaced(self):
        config = dict(self.config, app_name="NoticeHub Standalone", bundle_id="com.cletechguy.noticehub")
        icon = builder.validate(config, builder.ROOT)
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            off = base / "off"
            manifest = builder.prepare(config, icon, off)
            self.assertFalse(manifest["root3_integration"])
            self.assertFalse((off / "Resources/com.cletechguy.noticehub.root3-status.plist").exists())
            self.assertNotIn("/Library/Management/Scripts", (off / "scripts/uninstall.sh").read_text())
            on = base / "on"
            manifest = builder.prepare(config, icon, on, root3=True)
            self.assertTrue(manifest["root3_integration"])
            source = (on / "Sources/NoticeHubApp/NoticeHubGlassInbox.swift").read_text()
            self.assertIn("struct NoticeHubGlassInbox:", source)
            self.assertNotIn("struct NoticeHub StandaloneGlassInbox:", source)
            self.assertIn('forResource: "NoticeHub Standalone"', source)
            self.assertIn('.executable(name: "noticehub-cli",', (on / "Package.swift").read_text())
            self.assertIn('$bin/noticehub-cli', (on / "scripts/build-app.sh").read_text())
            self.assertIn('dist/noticehub-cli', (on / "scripts/build-pkg.sh").read_text())
            self.assertEqual(manifest["helper_path"], "/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli")
            daemon = plistlib.loads((on / "Resources/com.cletechguy.noticehub.root3-status.plist").read_bytes())
            profile = plistlib.loads((on / "root3-preferences.plist").read_bytes())
            item = profile["Rows"][0]["Items"][0]
            self.assertEqual(item["ExtensionID"], "noticehub-unread")
            self.assertEqual(item["Action"], "com.cletechguy.noticehub")
            self.assertEqual(daemon["Label"], "com.cletechguy.noticehub.root3-status")
            self.assertEqual(daemon["ProgramArguments"], [item["OnAppearAction"], "--background"])
            path = item["OnAppearAction"]
            self.assertEqual(path, "/Library/Management/Scripts/noticehub-root3-status.sh")
            for name in ("packaging/scripts/root3-preinstall", "packaging/scripts/root3-postinstall", "scripts/uninstall.sh"):
                self.assertIn(path, (on / name).read_text())
                self.assertNotIn("root3-notice-status.sh", (on / name).read_text())
            self.assertIn(manifest["helper_path"], (on / "scripts/noticehub-root3-status.sh").read_text())
            self.assertIn("Resources/com.cletechguy.noticehub.root3-status.plist", (on / "scripts/build-pkg.sh").read_text())
            custom = base / "other"
            builder.prepare(self.config, icon, custom, root3=True)
            custom_item = plistlib.loads((custom / "root3-preferences.plist").read_bytes())["Rows"][0]["Items"][0]
            self.assertNotEqual(custom_item["ExtensionID"], item["ExtensionID"])
            self.assertNotIn(".", custom_item["ExtensionID"])
            self.assertNotEqual(custom_item["OnAppearAction"], path)
            self.assertNotIn(path, (custom / "scripts/uninstall.sh").read_text())

    def test_rejects_bad_dimensions(self):
        raw=(builder.ROOT/'Resources/NoticeHub-icon.png').read_bytes()
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'dimensions.png'
            for width, height in [(512,256),(128,128),(4096,4096),(4097,4097)]:
                with self.subTest(width=width,height=height):
                    altered=bytearray(raw)
                    altered[16:24]=builder.struct.pack('>II',width,height)
                    path.write_bytes(altered)
                    with self.assertRaisesRegex(ValueError,'square'):
                        builder.validate(dict(self.config,icon=str(path)),builder.ROOT)

    def test_bad_icon_is_rejected_before_building(self):
        with tempfile.TemporaryDirectory() as tmp:
            icon=Path(tmp)/'bad.png'
            icon.write_bytes(b'not a png')
            with self.assertRaisesRegex(ValueError, 'PNG'):
                builder.validate(dict(self.config, icon=str(icon)), builder.ROOT)
            icon.write_bytes(b'x'*8_000_001)
            with self.assertRaisesRegex(ValueError, '8 MB'):
                builder.validate(dict(self.config, icon=str(icon)), builder.ROOT)

if __name__ == '__main__':
    unittest.main()
