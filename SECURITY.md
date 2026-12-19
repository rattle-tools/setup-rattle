# Security policy

Report vulnerabilities in this action privately through GitHub's "Report a vulnerability"
(Security tab) on https://github.com/rattle-tools/setup-rattle. Do not open public issues for them.

Scope: this action downloads a toolchain archive, verifies its SHA-256 and configures Bazel.
Checksums for known versions are pinned in `checksums.txt` so that a tampered release asset is
rejected. Rattle itself is an upstream research preview that is "not security audited" and must
not be used for untrusted or malicious code (see https://github.com/anthropics/rattle). This is
an unofficial community project, not affiliated with Anthropic.

Recommendations for consumers: pin the action to a full commit SHA, and do not share Bazel or
AnTT caches between trusted and untrusted jobs (upstream warns that a check does not defend
against forged caches).
