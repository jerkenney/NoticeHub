#!/usr/bin/env python3
"""Create an isolated branded source/build directory. Never install or publish."""
import argparse
import plistlib
import hashlib
import datetime
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_BUNDLE = "com.cletechguy.noticehub"
DEFAULT_ROOT = f"/Library/NoticeHub/{DEFAULT_BUNDLE}"
DEFAULT_SCRIPT = "noticehub-root3-status.sh"
DEFAULT_EXTENSION = "noticehub-unread"
OPTIONAL_FIELDS = {"managed_root", "helper_name", "app_executable", "root3_script", "root3_extension", "branding_payload_uuid", "branding_preferences_uuid"}
REQUIRED_FIELDS = {"app_name", "bundle_id", "team_id", "icon"}


def distribution(config):
    name, bundle, team = (config[k] for k in ("app_name", "bundle_id", "team_id"))
    suffix = hashlib.sha256(bundle.encode()).hexdigest()[:16]
    return dict(app_name=name, bundle_id=bundle, team_id=team,
                managed_root=config.get("managed_root", f"/Library/NoticeHub/{bundle}"),
                helper_name=config.get("helper_name", "noticehub-cli"),
                app_executable=config.get("app_executable", "noticehub-app"),
                root3_script=config.get("root3_script", DEFAULT_SCRIPT if bundle == DEFAULT_BUNDLE else f"noticehub-{suffix}-root3-status.sh"),
                root3_extension=config.get("root3_extension", DEFAULT_EXTENSION if bundle == DEFAULT_BUNDLE else f"noticehub-{suffix}-unread"))


def validate(config, base):
    if not isinstance(config, dict) or not REQUIRED_FIELDS <= config.keys() or config.keys() - REQUIRED_FIELDS - OPTIONAL_FIELDS:
        raise ValueError("Provide app_name, bundle_id, team_id and icon; use only documented optional identity overrides.")
    if not all(isinstance(value, str) for value in config.values()):
        raise ValueError("All distribution fields must be strings.")
    d = distribution(config)
    name, bundle, team = (d[k] for k in ("app_name", "bundle_id", "team_id"))
    if not re.fullmatch(r"[A-Za-z][A-Za-z0-9 -]{0,47}", name) or name != name.strip():
        raise ValueError("App name: 1–48 ASCII letters, digits, spaces or hyphens; begin with a letter.")
    if not re.fullmatch(r"[a-z][a-z0-9]*(?:\.[a-z][a-z0-9-]*){2,}", bundle) or len(bundle) > 120:
        raise ValueError("Use a lowercase reverse-DNS bundle ID with at least three components.")
    if not re.fullmatch(r"[A-Z0-9]{10}", team) or team == "UNSETTEAM0":
        raise ValueError("Team ID must be ten uppercase letters/digits, not a credential.")
    if not re.fullmatch(r"/Library/[A-Za-z0-9][A-Za-z0-9.-]*/[A-Za-z0-9][A-Za-z0-9.-]*", d["managed_root"]):
        raise ValueError("Managed root must be /Library/<parent>/<directory> with literal safe components.")
    for key in ("helper_name", "app_executable", "root3_extension"):
        if not re.fullmatch(r"[A-Za-z][A-Za-z0-9-]{0,120}", d[key]):
            raise ValueError(f"{key} must use ASCII letters, digits and hyphens and start with a letter.")
    if not re.fullmatch(r"[A-Za-z][A-Za-z0-9-]{0,110}\.sh", d["root3_script"]):
        raise ValueError("Root3 script must have a safe basename ending in .sh.")
    for key in ("branding_payload_uuid", "branding_preferences_uuid"):
        if key in config and not re.fullmatch(r"[0-9A-F]{8}(?:-[0-9A-F]{4}){3}-[0-9A-F]{12}", config[key]):
            raise ValueError(f"{key} must be a canonical uppercase UUID.")
    icon = (base / config["icon"]).resolve()
    if not icon.is_file() or icon.stat().st_size > 8_000_000:
        raise ValueError("Icon must be an existing PNG no larger than 8 MB.")
    raw = icon.read_bytes()
    if len(raw) < 33 or raw[:8] != b"\x89PNG\r\n\x1a\n" or raw[12:16] != b"IHDR":
        raise ValueError("Icon must be PNG. Recommended: square 1024 × 1024 pixels.")
    width, height = struct.unpack(">II", raw[16:24])
    if width != height or not 256 <= width <= 4096 or width * height > 16_000_000:
        raise ValueError("Icon must be square, 256–4096 pixels per side and at most 16 megapixels; use 1024 × 1024.")
    offset = 8
    while offset + 12 <= len(raw):
        length = struct.unpack(">I", raw[offset:offset + 4])[0]
        kind = raw[offset + 4:offset + 8]
        if kind == b"acTL":
            raise ValueError("Animated PNGs are not supported; use a static icon.")
        if offset + 12 + length > len(raw):
            raise ValueError("PNG is truncated.")
        offset += 12 + length
        if kind == b"IEND":
            break
    else:
        raise ValueError("PNG is missing its end marker.")
    return icon


def replace_required(text, old, new):
    if old not in text:
        raise ValueError(f"Template changed: expected {old!r}; update the builder before releasing.")
    return text.replace(old, new)


def prepare(config, icon, output, root3=False):
    d = distribution(config)
    name, bundle, team = (d[k] for k in ("app_name", "bundle_id", "team_id"))
    root = d["managed_root"]
    output.mkdir(parents=True, exist_ok=False)
    # Explicit allowlist: never copy private configs, history, secrets or build caches.
    for directory in ["Sources", "Tests", "Resources", "packaging"]:
        shutil.copytree(ROOT / directory, output / directory, ignore=shutil.ignore_patterns(".*", "__pycache__"))
    (output / "scripts").mkdir()
    for script in ["build-app.sh", "build-icon.sh", "build-pkg.sh", "verify_payloads.py", "notarize-pkg.sh", "mdm-alert.sh",
                   "mdm-notice-template.sh", "uninstall.sh"] + ([DEFAULT_SCRIPT] if root3 else []):
        shutil.copy2(ROOT / "scripts" / script, output / "scripts" / script)
    for basename in ["Package.swift", "LICENSE"]:
        shutil.copy2(ROOT / basename, output / basename)
    if not root3:
        (output / f"Resources/{DEFAULT_BUNDLE}.root3-status.plist").unlink()
        for script in ["root3-preinstall", "root3-postinstall"]:
            (output / "packaging/scripts" / script).unlink()
        path = output / "scripts/uninstall.sh"
        begin, rest = path.read_text().split("# Begin optional Root3 removal", 1)
        _, end = rest.split("# End optional Root3 removal.\n", 1)
        path.write_text(begin + end)

    path = output / "Sources/BrandingSupport/BrandingStore.swift"
    if name != "NoticeHub":
        path.write_text(replace_required(path.read_text(), '.appendingPathComponent("NoticeHub",',
                                         f'.appendingPathComponent("{bundle}",'))
    replace = {
        DEFAULT_ROOT: root,
        "/Library/NoticeHub": str(Path(root).parent),
        f'"Library", "NoticeHub", "{DEFAULT_BUNDLE}"': ", ".join(json.dumps(part) for part in Path(root).parts[1:]),
        DEFAULT_BUNDLE: bundle, "UNSETTEAM0": team, "noticehub-cli": d["helper_name"],
        "noticehub-app": d["app_executable"], DEFAULT_SCRIPT: d["root3_script"],
        DEFAULT_EXTENSION: d["root3_extension"],
    }
    if bundle != DEFAULT_BUNDLE or config.keys() & {"branding_payload_uuid", "branding_preferences_uuid"}:
        replace.update({
            "61991C79-DC85-4C1D-934A-D9184877170F": config.get("branding_preferences_uuid", str(uuid.uuid5(uuid.NAMESPACE_DNS, bundle + ".branding.preferences")).upper()),
            "36079528-9A39-4081-AD36-91A45918451B": config.get("branding_payload_uuid", str(uuid.uuid5(uuid.NAMESPACE_DNS, bundle + ".branding")).upper()),
        })
    tokens = re.compile("|".join(re.escape(k) for k in sorted(replace, key=len, reverse=True)) +
                        r"|(?<![A-Za-z0-9_-])NoticeHub(?![A-Za-z0-9_-])")
    for path in output.rglob("*"):
        if path.is_file() and path.suffix not in {".png", ".icns"}:
            text = tokens.sub(lambda match: replace.get(match[0], name), path.read_text())
            # Asset names and generated document names include the display-name prefix.
            for suffix in ("-icon.png", "-Organization.mobileconfig"):
                text = text.replace("NoticeHub" + suffix, name + suffix)
            path.write_text(text)

    for suffix in ["-icon.png", ".icns"]:
        old = output / "Resources" / ("NoticeHub" + suffix)
        new = output / "Resources" / (name + suffix)
        if old != new:
            old.rename(new)
    shutil.copyfile(icon, output / "Resources" / (name + "-icon.png"))
    for kind in ["agent"] + (["root3-status"] if root3 else []):
        path = output / f"Resources/{DEFAULT_BUNDLE}.{kind}.plist"
        path.rename(path.with_name(f"{bundle}.{kind}.plist"))
    if root3:
        script = output / "scripts" / DEFAULT_SCRIPT
        script.rename(script.with_name(d["root3_script"]))
        item = {"Type": "Extension", "Title": "IT Alerts", "ActionType": "App", "Action": bundle,
                "Symbol": "bell.badge", "ExtensionID": d["root3_extension"],
                "OnAppearAction": f'/Library/Management/Scripts/{d["root3_script"]}'}
        (output / "root3-preferences.plist").write_bytes(plistlib.dumps({
            "StatusBarIconNotifierEnabled": True, "Rows": [{"Items": [item]}]}))
    manifest = dict(d, helper_path=f'{root}/{d["helper_name"]}', root3_integration=root3)
    (output / "brand-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("config", type=Path)
    parser.add_argument("--with-root3", action="store_true",
                        help="Include isolated Root3 jobs, script and example managed preferences.")
    parser.add_argument("--prepare-only", action="store_true")
    parser.add_argument("--sign", action="store_true")
    parser.add_argument("--universal", action="store_true", help="Build both Apple Silicon and Intel slices.")
    parser.add_argument("--notarize", action="store_true")
    args = parser.parse_args()
    config = json.loads(args.config.read_text())
    icon = validate(config, args.config.resolve().parent)
    if args.notarize and not args.sign:
        raise ValueError("--notarize requires --sign.")
    if args.prepare_only and (args.sign or args.notarize):
        raise ValueError("--prepare-only cannot be combined with signing/notarization.")
    if args.sign:
        if config["bundle_id"].startswith("org.example."):
            raise ValueError("Choose an organization-owned bundle ID before signing a release.")
        for variable, prefix in [("SIGNING_IDENTITY", "Developer ID Application: "), ("INSTALLER_IDENTITY", "Developer ID Installer: ")]:
            value = os.environ.get(variable, "")
            if not value.startswith(prefix) or not value.endswith(f' ({config["team_id"]})'):
                raise ValueError(f"Set {variable} to an existing identity for the configured team.")
    if args.notarize and not os.environ.get("NOTARY_PROFILE"):
        raise ValueError("Set NOTARY_PROFILE to an existing Keychain credential profile name.")
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%SZ") + "-" + uuid.uuid4().hex[:8]
    output = ROOT / "dist/brands" / config["bundle_id"] / stamp
    prepare(config, icon, output, args.with_root3)
    env = dict(os.environ, TEAM_ID=config["team_id"], ENABLE_ROOT3="1" if args.with_root3 else "0", NOTICEHUB_UNIVERSAL="1" if args.universal else "0")
    if not args.sign:
        env.pop("SIGNING_IDENTITY", None)
        env.pop("INSTALLER_IDENTITY", None)
    if not args.prepare_only:
        for command in [["scripts/build-icon.sh"], ["swift", "test"], ["scripts/build-app.sh"],
                        ["scripts/build-pkg.sh"] + ([] if args.sign else ["--unsigned-review"])]:
            subprocess.run(command, cwd=output, env=env, check=True)
        if args.notarize:
            subprocess.run(["scripts/notarize-pkg.sh"], cwd=output, env=env, check=True)
    print(f"Brand workspace: {output}")
    print("No installation, deployment or publication was performed.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"Brand build failed: {error}")
