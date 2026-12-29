"""Inspect unsigned components before product assembly. Never run installer scripts."""
from pathlib import Path
import stat
import subprocess
import sys

APP = "./NoticeHub.app"
BINARY = APP + "/Contents/MacOS/noticehub-app"
REQUIRED = {
    "app": {APP: "40755", APP + "/Contents/Info.plist": "100644", BINARY: "100755"},
    "helper": {"./noticehub-cli": "100755"},
    "agent": {"./com.cletechguy.noticehub.agent.plist": "100644"},
    "root3-status": {"./com.cletechguy.noticehub.root3-status.plist": "100644"},
}
SCRIPTS = {
    "app": {"preinstall": "packaging/scripts/preinstall"},
    "agent": {"postinstall": "packaging/scripts/postinstall"},
    "root3-status": {"preinstall": "packaging/scripts/root3-preinstall",
                     "postinstall": "packaging/scripts/root3-postinstall",
                     "noticehub-root3-status.sh": "scripts/noticehub-root3-status.sh"},
}


def check_bom(component, listing):
    required = REQUIRED[component]
    seen = set()
    for row in listing.splitlines():
        name, mode, uid, gid = row.split("\t")
        # The component root denotes the existing installation destination.
        if name == ".":
            continue
        allowed = {required[name]} if name in required else set()
        if component == "app" and name.startswith(APP + "/") and name not in required:
            allowed = {"40755", "100644"}
        if name in seen or mode not in allowed or (uid, gid) != ("0", "0"):
            raise ValueError(f"{component}: unexpected archive entry {row!r}")
        seen.add(name)
    missing = required.keys() - seen
    if missing:
        raise ValueError(f"{component}: missing {sorted(missing)}")


def check_scripts(component, directory, source):
    expected = SCRIPTS.get(component, {})
    actual = {p.name for p in directory.iterdir()} if directory.exists() else set()
    if actual != expected.keys():
        raise ValueError(f"{component}: unexpected installer script set {sorted(actual)}")
    for name, relative in expected.items():
        script = directory / name
        if (script.lstat().st_mode != stat.S_IFREG | 0o755 or
                script.read_bytes() != (source / relative).read_bytes()):
            raise ValueError(f"{component}: unexpected installer script mode or content for {name}")


def verify(stage, source, root3):
    components = ["app", "helper", "agent"]
    if root3:
        components.append("root3-status")
    for component in components:
        archive = stage / "components" / (component + ".pkg")
        expanded = stage / (component + "-payload-audit")
        subprocess.run(["/usr/sbin/pkgutil", "--expand", archive, expanded], check=True)
        listing = subprocess.check_output(["/usr/bin/lsbom", "-p", "fmug", expanded / "Bom"], text=True)
        check_bom(component, listing)
        check_scripts(component, expanded / "Scripts", source)
        print(f"Verified archived {component} payload and scripts.")


if __name__ == "__main__":
    verify(Path(sys.argv[1]), Path(__file__).resolve().parents[1], sys.argv[2] == "1")
