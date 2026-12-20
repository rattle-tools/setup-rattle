# Changelog

## 1.1.1 - 2026-12-20
- README: the usage example now uses `actions/checkout@v7` and toolchain `0.2.0`, and mentions `stdlib`. No change to the action itself.

## 1.1.0 - 2026-12-19
- Supports toolchain 0.2.0 (its checksum is pinned once released); older versions are unchanged.
- New input `stdlib`: prebuilds the standard library so the 0.2.0 wrappers work unproved without further setup.
- Cache safety: the cache key includes the expected archive hash, and a cached tree is reused only if its archive-hash marker matches.
- Image variants (slim, full, dev) are documented as container images; the action has no variant input.

## 1.0.3
- Use the latest `actions/cache` (v6) inside the action, and `actions/checkout` v7 in the test workflow.
  No change to inputs or behavior.

## 1.0.2
- Rename the action to "Install Rattle Toolchain (community)" because the Marketplace rejected
  "Setup Rattle (unofficial)" as a duplicate name. The repository and `uses:` path are unchanged.

## 1.0.1
- Fix: the cache key used `hashFiles` on the action's own directory, which GitHub rejects, so every
  run with the default `cache: true` failed. The key now uses the version and `sha256` input.
  1.0.0 is unusable with caching enabled; use 1.0.1 or later.

## 1.0.0
- Initial release: installs the precompiled toolchain from rattle-tools/rattle-toolchain,
  verifies the archive SHA-256, exports `RATTLE_HOME`, extends `PATH`, writes a bazelrc entry
  that resolves `bazel_dep(name = "rattle")`, and installs a checksum-verified Bazel 9.3.1.
- Linux x86-64 only; other platforms fail with an explicit error.
