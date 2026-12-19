#!/usr/bin/env bash
# Rejects anything but Linux x86-64 with AVX2, which is all that Rattle supports.
set -euo pipefail
os=${RUNNER_OS_NAME:-$(uname -s)}
arch=${RUNNER_ARCH_NAME:-$(uname -m)}
case "$os" in Linux) ;; *) echo "::error::setup-rattle supports Linux only (got $os). Rattle targets x86-64 Linux." >&2; exit 1 ;; esac
case "$arch" in X64|x86_64|amd64) ;; *) echo "::error::setup-rattle supports x86-64 only (got $arch)." >&2; exit 1 ;; esac
if ! grep -qm1 -w avx2 /proc/cpuinfo; then
  echo "::error::This CPU does not report AVX2, which Rattle requires." >&2; exit 1
fi
echo "Platform OK: $os/$arch with AVX2"
