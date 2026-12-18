#!/bin/bash
# Purpose: Submit a root-authenticated alert from an Addigy Custom Script.
# Requires installed 0.2+ pilot. End-to-end Addigy testing pending.
set -euo pipefail
if [[ $EUID -ne 0 ]]; then echo "Run as root through Addigy or sudo." >&2; exit 4; fi
helper="/Library/NoticeHub/com.cletechguy.noticehub/noticehub-cli"
if [[ ! -x "$helper" ]]; then echo "Installed helper missing." >&2; exit 5; fi
exec "$helper" "$@"
