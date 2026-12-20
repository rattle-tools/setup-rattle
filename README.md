# setup-rattle

Unofficial GitHub Action that installs a precompiled [Rattle](https://github.com/anthropics/rattle)
toolchain from [rattle-tools/rattle-toolchain](https://github.com/rattle-tools/rattle-toolchain)
releases. It avoids the 4-6 hour compiler bootstrap. Not affiliated with Anthropic.

## Usage

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: rattle-tools/setup-rattle@v1
    with:
      version: '0.2.0'
  - run: bazel build //...
```

To use the toolchain's `rattle-run`, `rattle-build` and `rattle-check` commands (toolchain 0.2.0 and later) without further setup, add `stdlib: 'true'`; then
`rattle-check hello.rs` compiles without checking proofs, and says so. Omitting `version` installs 0.1.0, the default of the `v1` action, so existing workflows do not change.

Your `MODULE.bazel` needs only:

```starlark
bazel_dep(name = "rattle")
```

The action adds `--override_module=rattle=<toolchain>/rattle` to `~/.bazelrc`, so no
`local_path_override` is required. See `examples/` in the toolchain repository.

## Inputs

| Input | Default | Description |
|---|---|---|
| `version` | `0.1.0` | Toolchain release (tag `v<version>`). |
| `sha256` | pinned | Expected archive SHA-256. Overrides `checksums.txt`. |
| `repository` | `rattle-tools/rattle-toolchain` | Release host. |
| `install-bazel` | `true` | Install checksum-verified Bazel matching the toolchain. |
| `stdlib` | `false` | Prebuild the standard library (no proofs, cached) so `rattle-run`, `rattle-build` and `rattle-check` work unproved right away. Toolchain 0.2.0 and later. Needs `install-bazel`. |
| `cache` | `true` | Cache the extracted toolchain (`actions/cache`). The key includes the archive's SHA-256. |

Outputs: `rattle-home`, `version`, `cache-hit`. The action also exports `RATTLE_HOME` and puts
`rattle` (and `bazel`) on `PATH`.

## The `rattle-run` / `rattle-build` / `rattle-check` commands (0.2.0 and later)

The 0.2.0 archive ships these wrappers and the action puts them on `PATH`. `rattle-check --proved DIR` verifies proofs through Bazel
with nothing else to configure. Add `stdlib: 'true'` and unproved builds work too:

```yaml
- uses: rattle-tools/setup-rattle@v1
  with:
    version: '0.2.0'
    stdlib: 'true'
- run: rattle-run hello.rs                 # unproved, announced as such
- run: rattle-check --proved my-crate      # proof verification
```

## Image variants are for containers, not for this action

The Docker images come in three variants (`slim`: unproved only, `full`: proofs offline, `dev`: Bazel and the source tree). This action
installs the archive on the runner and has no variant input. To use an image variant in a job, run the job in a container:

```yaml
jobs:
  verify:
    runs-on: ubuntu-24.04
    container: ghcr.io/rattle-tools/rattle:full
    steps:
      - uses: actions/checkout@v7
      - run: rattle-check --proved .
```

## Checksums

The archive is verified before extraction, and a cached toolchain is used only if it was installed from exactly the archive that is expected now (an archive-hash marker is checked on every cache hit, and the files are re-verified against `SHA256SUMS`). Versions listed in `checksums.txt` are pinned in the
action itself. For a version not listed, the action falls back to the `.sha256` file published with
the release and prints a warning; pass `sha256` to pin it yourself.

## Requirements and limits

- Linux x86-64 runners with AVX2 (e.g. `ubuntu-24.04`). Windows, macOS and ARM fail immediately.
- gcc and network access for Bazel module downloads (present on GitHub-hosted Ubuntu runners).
- The first build of a project checks the standard library and logic (about 3 minutes on 16 cores
  in our clean-room test); cache Bazel's output base between runs if that matters.
- Upstream warns Rattle is not security audited and must not process untrusted code. Do not share
  Bazel or proof caches with untrusted jobs or pull requests from forks.

## Status

Tested locally: install script (checksum, idempotency, input validation, platform rejection) and a
consumer project built in a clean Ubuntu 24.04 container. The composite wiring runs on a GitHub
runner by `.github/workflows/test.yml`, which downloads the toolchain releases `v0.1.0` and `v0.2.0`
(the latter also exercises `stdlib` and the `rattle-run`/`rattle-check` wrappers on a runner).

## Marketplace

Publishing to the GitHub Marketplace is a manual step: after pushing tag `v1.0.0`, open the
repository's Releases page, draft a release from the tag, tick "Publish this Action to the GitHub
Marketplace", pick the categories, and accept the Marketplace developer agreement. The `v1` tag
is moved automatically by `release.yml`.

License: Apache-2.0.
