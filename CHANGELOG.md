# Changelog

## 1.0.0 - unreleased
- Initial release: installs the precompiled toolchain from rattle-tools/rattle-toolchain,
  verifies the archive SHA-256, exports `RATTLE_HOME`, extends `PATH`, writes a bazelrc entry
  that resolves `bazel_dep(name = "rattle")`, and installs a checksum-verified Bazel 9.3.1.
- Linux x86-64 only; other platforms fail with an explicit error.
