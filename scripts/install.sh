#!/usr/bin/env bash
# Installs the toolchain archive. Inputs come from environment variables (see action.yml).
# Also usable outside Actions: GITHUB_PATH/GITHUB_ENV/GITHUB_OUTPUT are optional.
set -euo pipefail

version=${INPUT_VERSION:?version is required}
repo=${INPUT_REPOSITORY:-rattle-tools/rattle-toolchain}
want_sha=${INPUT_SHA256:-}
install_bazel=${INPUT_INSTALL_BAZEL:-true}
root=${INSTALL_ROOT:?INSTALL_ROOT is required}
action_path=${ACTION_PATH:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}

# Versions are plain semver; refuse anything that could escape the path or the URL.
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]] || { echo "::error::invalid version '$version'" >&2; exit 1; }
[[ $repo =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "::error::invalid repository '$repo'" >&2; exit 1; }

name=rattle-$version-linux-x86_64
archive=$name.tar.gz
base=${INPUT_DOWNLOAD_URL:-https://github.com/$repo/releases/download/v$version}
dest=$root/$version
home=$dest/$name

emit() { # key value
  [ -n "${GITHUB_OUTPUT:-}" ] && echo "$1=$2" >> "$GITHUB_OUTPUT"
  return 0
}

if [ -x "$home/bin/rattle" ] && (cd "$home" && sha256sum --quiet -c SHA256SUMS >/dev/null 2>&1); then
  echo "Using cached toolchain at $home"
  emit cache-hit true
else
  emit cache-hit false
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  curl -fsSL --retry 3 -o "$tmp/$archive" "$base/$archive" \
    || { echo "::error::could not download $base/$archive (is version $version released?)" >&2; exit 1; }

  if [ -z "$want_sha" ]; then
    want_sha=$(awk -v f="$archive" '$2 == f {print $1}' "$action_path/checksums.txt")
  fi
  if [ -z "$want_sha" ]; then
    echo "::warning::$archive has no checksum pinned in setup-rattle; using the checksum published next to the release. Pass 'sha256' to pin it." >&2
    curl -fsSL --retry 3 -o "$tmp/$archive.sha256" "$base/$archive.sha256"
    want_sha=$(cut -d' ' -f1 "$tmp/$archive.sha256")
  fi
  [[ $want_sha =~ ^[0-9a-f]{64}$ ]] || { echo "::error::malformed checksum '$want_sha'" >&2; exit 1; }
  got=$(sha256sum "$tmp/$archive" | cut -d' ' -f1)
  if [ "$got" != "$want_sha" ]; then
    echo "::error::checksum mismatch for $archive: expected $want_sha, got $got" >&2; exit 1
  fi
  echo "Checksum verified: $got"

  rm -rf "$dest"; mkdir -p "$dest"
  tar -xzf "$tmp/$archive" -C "$dest"
  [ -d "$home" ] || { echo "::error::archive did not contain $name/" >&2; exit 1; }
  (cd "$home" && sha256sum --quiet -c SHA256SUMS) || { echo "::error::extracted files do not match SHA256SUMS" >&2; exit 1; }
fi

# Bazel integration: point `bazel_dep(name = "rattle")` at the toolchain, for every project.
rc=${BAZELRC_PATH:-$HOME/.bazelrc}
marker="# setup-rattle $version"
touch "$rc"
if ! grep -qxF "$marker" "$rc"; then
  { echo "$marker"; sed "s|@RATTLE_HOME@|$home|" "$home/share/rattle.bazelrc.template"; } >> "$rc"
fi

if [ "$install_bazel" = true ]; then
  # shellcheck source=/dev/null
  bazel_version=$(sed -n 's/.*"bazel": "\([^"]*\)".*/\1/p' "$home/TOOLCHAIN.json")
  bin=$dest/bazel-$bazel_version
  if [ ! -x "$bin" ]; then
    want=$(awk -v v="$bazel_version" '$2 == "bazel-" v "-linux-x86_64" {print $1}' "$action_path/bazel-checksums.txt")
    [ -n "$want" ] || { echo "::error::no pinned checksum for bazel $bazel_version" >&2; exit 1; }
    curl -fsSL --retry 3 -o "$bin.part" "https://releases.bazel.build/$bazel_version/release/bazel-$bazel_version-linux-x86_64"
    [ "$(sha256sum "$bin.part" | cut -d' ' -f1)" = "$want" ] || { rm -f "$bin.part"; echo "::error::bazel checksum mismatch" >&2; exit 1; }
    chmod +x "$bin.part"; mv "$bin.part" "$bin"
  fi
  mkdir -p "$dest/bin"; ln -sf "$bin" "$dest/bin/bazel"
  [ -n "${GITHUB_PATH:-}" ] && echo "$dest/bin" >> "$GITHUB_PATH"
fi

[ -n "${GITHUB_PATH:-}" ] && echo "$home/bin" >> "$GITHUB_PATH"
[ -n "${GITHUB_ENV:-}" ] && echo "RATTLE_HOME=$home" >> "$GITHUB_ENV"
emit rattle-home "$home"
emit version "$version"
echo "Rattle $version installed at $home"
