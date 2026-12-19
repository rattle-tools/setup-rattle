#!/usr/bin/env bash
# End-to-end: install via scripts/install.sh exactly as the action does, then build and run an
# independent consumer project (tests/consumer) that never sees the toolchain source tree.
# Usage: tests/consumer-e2e.sh <archive-dir>   (run inside a clean Linux x86-64 environment)
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
dir=$(cd "${1:?archive dir}" && pwd)
t=$(mktemp -d); : > "$t/path"; : > "$t/env"; : > "$t/out"
HOME=$t/home; export HOME; mkdir -p "$HOME"
env INPUT_VERSION="${VERSION:-0.1.0}" INSTALL_ROOT="$t/root" ACTION_PATH="$here" \
    INPUT_DOWNLOAD_URL="file://$dir" GITHUB_PATH="$t/path" GITHUB_ENV="$t/env" GITHUB_OUTPUT="$t/out" \
    INPUT_INSTALL_BAZEL=true "$here/scripts/install.sh"
# What the runner does with GITHUB_PATH / GITHUB_ENV for later steps:
extra=$(tac "$t/path" | paste -sd: -)
export PATH="$extra:$PATH"
set -a; . "$t/env"; set +a
cp -R "$here/tests/consumer" "$t/project"; cd "$t/project"
bazel --version
bazel build //...
out=$(bazel-bin/hello)
[ "$out" = "Hello from Rattle" ] || { echo "FAIL unexpected output: $out"; exit 1; }
echo "PASS consumer project built with setup-rattle toolchain and ran"
