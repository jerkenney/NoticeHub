"""Stage the checked-in Markdown as GitHub wiki pages, without publishing."""
import argparse
from pathlib import Path
import re
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[1]
WIKI = ROOT / "docs/wiki"
LINK = re.compile(r"\]\(([^\s)]+)\)")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="An existing empty directory")
    parser.add_argument("--source-url", required=True,
                        help="Repository blob URL ending with the source branch or commit")
    args = parser.parse_args()
    if not args.output.is_dir() or any(args.output.iterdir()):
        parser.error("output directory must exist and be empty")
    for page in sorted(WIKI.glob("*.md")):
        def replace(match):
            link = match.group(1)
            if link.startswith(("#", "https://", "http://", "mailto:")):
                return match.group()
            path, separator, anchor = link.partition("#")
            target = (page.parent / path).resolve()
            if not target.is_file() or ROOT not in target.parents:
                parser.error(f"{page.name}: invalid link {link}")
            if target.parent == WIKI and target.suffix == ".md":
                out = target.stem
            else:
                out = args.source_url.rstrip("/") + "/" + quote(target.relative_to(ROOT).as_posix())
            return "](" + out + separator + anchor + ")"
        (args.output / page.name).write_text(LINK.sub(replace, page.read_text()))
if __name__ == "__main__":
    main()
