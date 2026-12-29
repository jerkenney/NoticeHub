"""Use only generated data, unsigned fixture components and inert script files."""
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("audit", Path(__file__).resolve().parents[1] / "verify_payloads.py")
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


class PayloadTests(unittest.TestCase):
    def test_component_metadata(self):
        for component, entries in audit.REQUIRED.items():
            listing = "".join(f"{name}\t{mode}\t0\t0\n" for name, mode in entries.items())
            audit.check_bom(component, listing)
            for invalid in ("", listing * 2, listing.replace("\t0\t0", "\t501\t0"),
                            listing.replace("\t0\t0", "\t0\t20"),
                            listing + "./unexpected\t100644\t0\t0\n"):
                with self.subTest(component=component, invalid=invalid), self.assertRaises(ValueError):
                    audit.check_bom(component, invalid)
            for name, mode in entries.items():
                with self.subTest(name=name), self.assertRaises(ValueError):
                    audit.check_bom(component, listing.replace(name + "\t" + mode, name + "\t100666"))
        for mode in ("100755", "100666", "120777"):
            with self.assertRaises(ValueError):
                audit.check_bom("app", "".join(f"{n}\t{m}\t0\t0\n" for n, m in audit.REQUIRED["app"].items())
                                + f"./NoticeHub.app/resource\t{mode}\t0\t0\n")

    def test_real_fixture_components(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            (base / "components").mkdir()
            for component, entries in audit.REQUIRED.items():
                payload = base / component
                for name, mode in entries.items():
                    item = payload / name
                    if mode == "40755":
                        item.mkdir(parents=True)
                    else:
                        item.parent.mkdir(parents=True, exist_ok=True)
                        item.write_bytes(b"fixture")
                    item.chmod(int(mode, 8) & 0o777)
                for directory in payload.rglob("*"):
                    if directory.is_dir():
                        directory.chmod(0o755)
                args = ["/usr/bin/pkgbuild", "--root", payload, "--identifier", "org.example." + component,
                        "--version", "1", "--ownership", "recommended", "--install-location", "/Applications"]
                if component in audit.SCRIPTS:
                    scripts = base / (component + "-scripts")
                    scripts.mkdir()
                    for name, relative in audit.SCRIPTS[component].items():
                        source = base / relative
                        source.parent.mkdir(parents=True, exist_ok=True)
                        source.write_bytes(b"#!/bin/bash\nexit 1\n")
                        (scripts / name).write_bytes(source.read_bytes())
                        (scripts / name).chmod(0o755)
                    args.extend(["--scripts", scripts])
                subprocess.run(args + [base / "components" / (component + ".pkg")], check=True)
            audit.verify(base, base, True)
            directory = base / "root3-status-payload-audit/Scripts"
            script = directory / "noticehub-root3-status.sh"
            script.chmod(0o777)
            with self.assertRaises(ValueError):
                audit.check_scripts("root3-status", directory, base)
            script.chmod(0o755)
            script.write_bytes(b"changed")
            with self.assertRaises(ValueError):
                audit.check_scripts("root3-status", directory, base)
