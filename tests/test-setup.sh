#!/usr/bin/env bash
# Local tests of scripts/install.sh and scripts/check-platform.sh without GitHub.
# Usage: tests/test-setup.sh <archive-dir>   (dir holding rattle-<v>-linux-x86_64.tar.gz[.sha256])
# These exercise the same scripts the composite action runs; the action wiring itself is
# covered by .github/workflows/test.yml on a real runner.
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
dir=$(cd "${1:?archive dir}" && pwd)
version=${VERSION:-0.1.0}
failures=0
ok()   { echo "PASS $*"; }
bad()  { echo "FAIL $*"; failures=$((failures+1)); }

run_install() { # extra env as args
  local t; t=$(mktemp -d)
  : > "$t/path"; : > "$t/env"; : > "$t/out"
  env INPUT_VERSION="$version" INSTALL_ROOT="$t/root" ACTION_PATH="$here" \
      INPUT_DOWNLOAD_URL="file://$dir" BAZELRC_PATH="$t/bazelrc" INPUT_SHA256="${SHA256:-}" \
      GITHUB_PATH="$t/path" GITHUB_ENV="$t/env" GITHUB_OUTPUT="$t/out" \
      INPUT_INSTALL_BAZEL=false "$@" "$here/scripts/install.sh" >"$t/log" 2>&1
  RC=$?; T=$t
}

# 1. Successful install with the pinned checksum.
run_install
[ $RC = 0 ] && ok "install succeeds" || { bad "install failed"; cat "$T/log"; }
home=$(sed -n 's/^rattle-home=//p' "$T/out")
[ -x "$home/bin/rattle" ] && ok "rattle installed" || bad "rattle missing"
grep -q "^RATTLE_HOME=$home$" "$T/env" && ok "RATTLE_HOME exported" || bad "RATTLE_HOME not exported"
grep -qx "$home/bin" "$T/path" && ok "PATH updated" || bad "PATH not updated"
grep -q "override_module=rattle=$home/rattle" "$T/bazelrc" && ok "bazelrc override written" || bad "bazelrc override missing"
# 2. Idempotent / cache hit.
t_prev=$T
run_install INSTALL_ROOT="$t_prev/root" BAZELRC_PATH="$t_prev/bazelrc"
grep -q '^cache-hit=true' "$T/out" && ok "second run is a cache hit" || bad "no cache hit"
[ "$(grep -c override_module "$t_prev/bazelrc")" = 1 ] && ok "bazelrc not duplicated" || bad "bazelrc duplicated"
# 2b. The cache is bound to the expected archive: a marker is written, and a wrong or missing marker forces a reinstall.
dest=$(dirname "$home")
[ "$(cat "$dest/.archive-sha256" 2>/dev/null)" = "${SHA256:-$(awk '$2 ~ /rattle-/ {print $1; exit}' "$here/checksums.txt")}" ] && ok "archive hash marker written" || bad "marker missing or wrong"
echo 0000000000000000000000000000000000000000000000000000000000000000 > "$dest/.archive-sha256"
run_install INSTALL_ROOT="$t_prev/root" BAZELRC_PATH="$t_prev/bazelrc"
grep -q '^cache-hit=false' "$T/out" && ok "a cache with a wrong archive marker is not trusted (reinstalled)" || bad "stale marker accepted"
rm -f "$dest/.archive-sha256"
run_install INSTALL_ROOT="$t_prev/root" BAZELRC_PATH="$t_prev/bazelrc"
grep -q '^cache-hit=false' "$T/out" && [ -f "$dest/.archive-sha256" ] && ok "a cache without a marker is reinstalled and re-marked" || bad "missing marker accepted"
# The toolchain's wrappers ship in the archive and find their files through RATTLE_HOME.
wv=$(RATTLE_HOME="$home" "$home/bin/rattle-run" --version 2>&1 || true)
[ -x "$home/bin/rattle-run" ] && grep -q "community toolchain" <<<"$wv" && ok "rattle-run from the archive reports its version" || bad "wrapper missing or broken: $wv"
# resolve-checksum.sh feeds the cache key
r=$(INPUT_VERSION=$version INPUT_SHA256=abc ACTION_PATH="$here" "$here/scripts/resolve-checksum.sh"); [ "$r" = abc ] && ok "resolve-checksum: input wins" || bad "resolve input: $r"
r=$(INPUT_VERSION=9.9.9 ACTION_PATH="$here" "$here/scripts/resolve-checksum.sh"); [ "$r" = unpinned ] && ok "resolve-checksum: unknown version is 'unpinned'" || bad "resolve unpinned: $r"
# 3. Checksum mismatch is rejected.
run_install INPUT_SHA256=0000000000000000000000000000000000000000000000000000000000000000
[ $RC -ne 0 ] && grep -q 'checksum mismatch' "$T/log" && ok "bad checksum rejected" || bad "bad checksum accepted"
# 4. Malformed version / repository rejected.
run_install INPUT_VERSION='0.1.0/../../x'
[ $RC -ne 0 ] && grep -q 'invalid version' "$T/log" && ok "path-traversal version rejected" || bad "bad version accepted"
run_install INPUT_REPOSITORY='evil;rm -rf'
[ $RC -ne 0 ] && grep -q 'invalid repository' "$T/log" && ok "bad repository rejected" || bad "bad repository accepted"
# 5. Unknown version fails clearly.
run_install INPUT_VERSION=9.9.9
[ $RC -ne 0 ] && grep -q 'could not download' "$T/log" && ok "unreleased version fails clearly" || bad "unreleased version not rejected"
# 6. Platform checks.
RUNNER_OS_NAME=Windows RUNNER_ARCH_NAME=X64 "$here/scripts/check-platform.sh" >/dev/null 2>&1 && bad "Windows accepted" || ok "Windows rejected"
RUNNER_OS_NAME=macOS RUNNER_ARCH_NAME=ARM64 "$here/scripts/check-platform.sh" >/dev/null 2>&1 && bad "macOS accepted" || ok "macOS rejected"
RUNNER_OS_NAME=Linux RUNNER_ARCH_NAME=ARM64 "$here/scripts/check-platform.sh" >/dev/null 2>&1 && bad "Linux ARM64 accepted" || ok "Linux ARM64 rejected"
RUNNER_OS_NAME=Linux RUNNER_ARCH_NAME=X64 "$here/scripts/check-platform.sh" >/dev/null 2>&1 && ok "Linux X64 accepted" || bad "Linux X64 rejected"

echo "failures: $failures"; exit $failures
