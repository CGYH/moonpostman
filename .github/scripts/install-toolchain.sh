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
semver_is_numeric() {
  [[ "$1" =~ ^[0-9]+$ ]]
}

# Returns 0 when the installed prerelease is older than the required one.
semver_prerelease_is_older() {
  local installed="$1"
  local required="$2"
  local -a installed_parts required_parts
  local IFS='.'
  read -r -a installed_parts <<< "$installed"
  read -r -a required_parts <<< "$required"
  local limit="${#installed_parts[@]}"
  if (( ${#required_parts[@]} < limit )); then
    limit="${#required_parts[@]}"
  fi
  local index=0
  while (( index < limit )); do
    local left="${installed_parts[index]}"
    local right="${required_parts[index]}"
    if semver_is_numeric "$left" && semver_is_numeric "$right"; then
      if (( 10#${left} < 10#${right} )); then
        return 0
      fi
      if (( 10#${left} > 10#${right} )); then
        return 1
      fi
    elif semver_is_numeric "$left"; then
      return 0
    elif semver_is_numeric "$right"; then
      return 1
    else
      if [[ "$left" < "$right" ]]; then
        return 0
      fi
      if [[ "$left" > "$right" ]]; then
        return 1
      fi
    fi
    index=$((index + 1))
  done
  if (( ${#installed_parts[@]} < ${#required_parts[@]} )); then
    return 0
  fi
  return 1
}

# Returns 0 when the installed version is older than the required version.
version_is_older() {
  local installed="${1%%+*}"
  local required="${2%%+*}"
  local installed_core="${installed%%-*}"
  local required_core="${required%%-*}"
  local installed_pre=""
  local required_pre=""
  if [[ "$installed" == *-* ]]; then
    installed_pre="${installed#*-}"
  fi
  if [[ "$required" == *-* ]]; then
    required_pre="${required#*-}"
  fi
  local -a installed_numbers required_numbers
  local IFS='.'
  read -r -a installed_numbers <<< "${installed_core}"
  read -r -a required_numbers <<< "${required_core}"
  local index
  for index in 0 1 2; do
    local left="${installed_numbers[index]:-0}"
    local right="${required_numbers[index]:-0}"
    if ! semver_is_numeric "$left" || ! semver_is_numeric "$right"; then
      die "cannot parse version components in ${1} and ${2}"
    fi
    if (( 10#${left} < 10#${right} )); then
      return 0
    fi
    if (( 10#${left} > 10#${right} )); then
      return 1
    fi
  done
  if [[ -z "$installed_pre" && -z "$required_pre" ]]; then
    return 1
  fi
  if [[ -z "$installed_pre" ]]; then
    return 1
  fi
  if [[ -z "$required_pre" ]]; then
    return 0
  fi
  semver_prerelease_is_older "$installed_pre" "$required_pre"
}

if version_is_older "${moonc_version}" "${moonc_floor}"; then
  die "moonc ${moonc_version} is older than required ${moonc_floor}"
fi
if [[ -n "${installed_release}" && "${installed_release}" != "${verified_release}" ]]; then
  echo "::warning title=install-toolchain::installed ${installed_release}; verified release is ${verified_release}"
fi
log "toolchain OK"
