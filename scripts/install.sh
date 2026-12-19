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

# The expected SHA-256 of the archive: the input, else the value pinned in checksums.txt, else the checksum published
# next to the release (same origin as the archive, so it only protects against corruption).
resolve_sha() {
  if [ -z "$want_sha" ]; then want_sha=$(awk -v f="$archive" '$2 == f {print $1}' "$action_path/checksums.txt"); fi
  if [ -z "$want_sha" ]; then
    echo "::warning::$archive has no checksum pinned in setup-rattle; using the checksum published next to the release. Pass 'sha256' to pin it." >&2
    want_sha=$(curl -fsSL --retry 3 "$base/$archive.sha256" | cut -d' ' -f1) || true
  fi
  [[ $want_sha =~ ^[0-9a-f]{64}$ ]] || { echo "::error::no valid SHA-256 for $archive (got '$want_sha')" >&2; exit 1; }
}
resolve_sha

# A cached tree is used only if it was installed from exactly the archive we expect (marker) and its files are intact.
if [ -x "$home/bin/rattle" ] && [ "$(cat "$dest/.archive-sha256" 2>/dev/null)" = "$want_sha" ] \
   && (cd "$home" && sha256sum --quiet -c SHA256SUMS >/dev/null 2>&1); then
  echo "Using cached toolchain at $home (archive $want_sha)"
  emit cache-hit true
else
  if [ -e "$dest" ]; then echo "Cached toolchain does not match the expected archive or is damaged; reinstalling."; fi
  emit cache-hit false
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  curl -fsSL --retry 3 -o "$tmp/$archive" "$base/$archive" \
    || { echo "::error::could not download $base/$archive (is version $version released?)" >&2; exit 1; }

  got=$(sha256sum "$tmp/$archive" | cut -d' ' -f1)
  if [ "$got" != "$want_sha" ]; then
    echo "::error::checksum mismatch for $archive: expected $want_sha, got $got" >&2; exit 1
  fi
  echo "Checksum verified: $got"

  rm -rf "$dest"; mkdir -p "$dest"
  tar -xzf "$tmp/$archive" -C "$dest"
  [ -d "$home" ] || { echo "::error::archive did not contain $name/" >&2; exit 1; }
  (cd "$home" && sha256sum --quiet -c SHA256SUMS) || { echo "::error::extracted files do not match SHA256SUMS" >&2; exit 1; }
  printf '%s\n' "$want_sha" > "$dest/.archive-sha256"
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

if [ "${INPUT_STDLIB:-false}" = true ]; then
  if [ -f "$home/lib/std/std/std.rti" ]; then
    echo "Prebuilt standard library already present."
  else
    command -v "$dest/bin/bazel" >/dev/null 2>&1 || [ "$install_bazel" = true ] || { echo "::error::stdlib=true needs Bazel (install-bazel: true)" >&2; exit 1; }
    echo "Building the standard library's code outputs (no proofs), used by rattle-run/rattle-build/rattle-check without --proved..."
    bz=$dest/bin/bazel; [ -x "$bz" ] || bz=bazel
    # --nohome_rc: ~/.bazelrc carries the consumer override (rattle=this tree), which is invalid when rattle is itself the root module.
    (cd "$home/rattle" && "$bz" --nohome_rc build --output_groups=code //library/core //library/os //library/access //library/heap //library/global //library/alloc //library/std)
    bin=$(cd "$home/rattle" && "$bz" --nohome_rc info bazel-bin)
    for c in core os access heap global alloc std; do
      mkdir -p "$home/lib/std/$c" && cp -L "$bin/library/$c/$c".rt* "$home/lib/std/$c/"
    done
    [ -f "$home/lib/std/std/std.rti" ] || { echo "::error::the standard library build produced no std.rti" >&2; exit 1; }
  fi
fi

[ -n "${GITHUB_PATH:-}" ] && echo "$home/bin" >> "$GITHUB_PATH"
[ -n "${GITHUB_ENV:-}" ] && echo "RATTLE_HOME=$home" >> "$GITHUB_ENV"
emit rattle-home "$home"
emit version "$version"
echo "Rattle $version installed at $home"
