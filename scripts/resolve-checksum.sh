#!/usr/bin/env bash
# Prints the expected archive SHA-256 for the cache key: the input, else the pinned value, else "unpinned".
# The cache key must change if the expected archive changes, so a pinned-checksum update never reuses an old cache.
set -euo pipefail
version=${INPUT_VERSION:?}
action_path=${ACTION_PATH:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
sha=${INPUT_SHA256:-}
[ -n "$sha" ] || sha=$(awk -v f="rattle-$version-linux-x86_64.tar.gz" '$2 == f {print $1}' "$action_path/checksums.txt")
[ -n "$sha" ] || sha=unpinned
[ -z "${GITHUB_OUTPUT:-}" ] || echo "sha256=$sha" >> "$GITHUB_OUTPUT"
echo "$sha"
