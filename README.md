# setup-rattle

Unofficial GitHub Action that installs a precompiled [Rattle](https://github.com/anthropics/rattle)
toolchain from [rattle-tools/rattle-toolchain](https://github.com/rattle-tools/rattle-toolchain)
releases. It avoids the 4-6 hour compiler bootstrap. Not affiliated with Anthropic.

## Usage

```yaml
steps:
  - uses: actions/checkout@v4
  - uses: rattle-tools/setup-rattle@v1
    with:
      version: '0.1.0'
  - run: bazel build //...
```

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
| `cache` | `true` | Cache the extracted toolchain (`actions/cache`). |

Outputs: `rattle-home`, `version`, `cache-hit`. The action also exports `RATTLE_HOME` and puts
`rattle` (and `bazel`) on `PATH`.

## Checksums

The archive is verified before extraction. Versions listed in `checksums.txt` are pinned in the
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
runner only via `.github/workflows/test.yml`, which requires the toolchain release `v0.1.0` to
exist.

## Marketplace

Publishing to the GitHub Marketplace is a manual step: after pushing tag `v1.0.0`, open the
repository's Releases page, draft a release from the tag, tick "Publish this Action to the GitHub
Marketplace", pick the categories, and accept the Marketplace developer agreement. The `v1` tag
is moved automatically by `release.yml`.

License: Apache-2.0.
