#!/usr/bin/env bash
# Install the MoonBit toolchain and enforce the compiler floor. The public
# installer serves the latest release; .moonbit-version records the release
# used for the repository's local verification.
set -Eeuo pipefail

trap 'rc=$?; echo "::error title=install-toolchain::exited ${rc} on: ${BASH_COMMAND}"' ERR

die() {
  echo "::error title=install-toolchain::$*"
  exit 1
}

log() {
  echo "[toolchain] $*"
}

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" ||
  die "cannot resolve the script directory"
repo_root="$(cd "${script_dir}/../.." && pwd)" ||
  die "cannot resolve the repository root"
cd "${repo_root}" || die "cannot enter ${repo_root}"

[[ -f .moonbit-version ]] || die ".moonbit-version is missing"
[[ -f .moonc-minimum ]] || die ".moonc-minimum is missing"
verified_release="$(tr -d '[:space:]' < .moonbit-version)"
moonc_floor="$(tr -d '[:space:]' < .moonc-minimum)"
moonc_floor="${moonc_floor#v}"
[[ -n "${verified_release}" && -n "${moonc_floor}" ]] ||
  die "toolchain version files must not be empty"

moon_home="${MOON_HOME:-$HOME/.moon}"
moon_bin="${moon_home}/bin"
log "verified_release=${verified_release} floor=${moonc_floor}"

if [[ -x "${moon_bin}/moon" ]]; then
  log "reusing cached toolchain"
else
  installer="$(mktemp)" || die "cannot create a temporary file"
  curl -fsSL --retry 3 --retry-delay 2 \
    -o "${installer}" "https://cli.moonbitlang.com/install/unix.sh" ||
    die "failed to download the installer"
  bash "${installer}" || die "the installer failed"
  rm -f "${installer}"
fi

export PATH="${moon_bin}:${PATH}"
if [[ -n "${GITHUB_PATH:-}" ]]; then
  echo "${moon_bin}" >> "${GITHUB_PATH}"
fi
command -v moon > /dev/null 2>&1 || die "moon is not on PATH"

version_report="$(moon version --all)"
echo "${version_report}"
moonc_version="$(echo "${version_report}" |
  sed -n 's/^moonc v\{0,1\}\([^ ]*\).*/\1/p' | head -n 1)"
installed_release="$(echo "${version_report}" |
  sed -n 's/^moon \([^ ]*\).*/\1/p' | head -n 1)"
[[ -n "${moonc_version}" ]] || die "cannot parse moonc version"

# Compare semantic versions without treating a final release as older than
# its prereleases. Build metadata is retained for diagnostics, not ordering.
version_core="${moonc_version%%+*}"
floor_core="${moonc_floor%%+*}"
installed_numbers="${version_core%%-*}"
floor_numbers="${floor_core%%-*}"
installed_prerelease="${version_core#${installed_numbers}}"
floor_prerelease="${floor_core#${floor_numbers}}"
installed_major="${installed_numbers%%.*}"
floor_major="${floor_numbers%%.*}"
installed_minor="${installed_numbers#*.}"
installed_minor="${installed_minor%%.*}"
floor_minor="${floor_numbers#*.}"
floor_minor="${floor_minor%%.*}"
installed_patch="${installed_numbers##*.}"
floor_patch="${floor_numbers##*.}"
version_is_older=false
if (( installed_major < floor_major )); then
  version_is_older=true
elif (( installed_major == floor_major && installed_minor < floor_minor )); then
  version_is_older=true
elif (( installed_major == floor_major && installed_minor == floor_minor && installed_patch < floor_patch )); then
  version_is_older=true
elif [[ "${installed_numbers}" == "${floor_numbers}" &&
  "${installed_prerelease}" != "${floor_prerelease}" ]]; then
  if [[ "${floor_prerelease}" == "${floor_core}" ]]; then
    version_is_older=true
  elif [[ "${installed_prerelease}" != "${version_core}" &&
    "${installed_prerelease}" < "${floor_prerelease}" ]]; then
    version_is_older=true
  fi
fi
if [[ "${version_is_older}" == true ]]; then
  die "moonc ${moonc_version} is older than required ${moonc_floor}"
fi
if [[ -n "${installed_release}" && "${installed_release}" != "${verified_release}" ]]; then
  echo "::warning title=install-toolchain::installed ${installed_release}; verified release is ${verified_release}"
fi
log "toolchain OK"
