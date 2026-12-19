# Changelog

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
