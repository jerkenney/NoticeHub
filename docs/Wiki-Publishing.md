# Publish and maintain the NoticeHub GitHub Wiki

The canonical source is [docs/wiki](wiki/Home.md). Make all lasting changes there and review them in the source repository first. The GitHub Wiki is a rendered copy, not a second documentation source.

## Prepare without publishing

Keep the repository private until the maintainer explicitly approves publication. No subscription change is needed. Review the Markdown and assets in the source repository. Record artwork provenance and any required permissions separately from the source-code license; generated artwork alone is not proof of clearance for its inputs. Keep unresolved artwork and compatibility checks on the private release checklist. Then stage the wiki locally from the exact revision being reviewed:

```sh
staging="$(mktemp -d)"
python3 docs/export-wiki.py "$staging" --source-url https://github.com/jerkenney/NoticeHub/blob/main
ls -1 "$staging"
```

The exporter checks relative file targets, converts page links to wiki routes and makes supporting file links absolute. Review the exported Home and grouped sidebar and check the code fences and screenshot targets. Only export the checked-in public-safe pages. App source, screenshots, build output, signing material and private deployment or audit records must not be copied into the wiki Git repository.

## Publish after visibility approval

1. Confirm the publication target is **jerkenney/NoticeHub**. Keep the legacy repository private. Verify release gates separately; preparing or enabling a wiki is not authorization to release a binary.
2. On the newly public NoticeHub repository, open **Settings → General → Features**. Enable **Wikis** and verify **Restrict editing to collaborators only** is selected. See [GitHub's wiki permissions guide](https://docs.github.com/en/communities/documenting-your-project-with-wikis/changing-access-permissions-for-wikis).
3. Open **Wiki**. If it is empty, create the initial Home page. Clone the wiki from its Git URL, copy only the staged Markdown files, including `_Sidebar.md`, review the diff, and push to the wiki's default branch. Delete a stale page only if it was intentionally removed from the canonical docs.
4. In a signed-out browser, open the wiki Home and click through all sidebar entries and cross-links. Confirm inline screenshots and the gallery load with neutral examples. Check that fenced commands render and copy correctly. Test any install, send, remove, or configuration commands only on an approved isolated Mac, never as a live smoke test on a production device.
5. After the Wiki URL works signed out, update the source README's Documentation section and navigation to link directly to [the GitHub Wiki](https://github.com/jerkenney/NoticeHub/wiki). Retain a link to [the version-controlled documentation](wiki/Home.md).

For later updates, repeat the export and review from the current canonical source. Do not make wiki-only fixes; bring any emergency correction back to the checked-in docs before the next export.
