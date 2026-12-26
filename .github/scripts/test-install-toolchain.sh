#!/usr/bin/env bash
# Regression tests for the compiler-floor comparison in install-toolchain.sh.
# Runs offline with a fake moon binary and temporary directories only.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "${script_dir}/../.." && pwd)"
installer="${script_dir}/install-toolchain.sh"
verified_release="$(tr -d '[:space:]' < "${repo_root}/.moonbit-version")"
work_dir="$(mktemp -d)"
trap 'rm -rf "${work_dir}"' EXIT

failures=0
checks=0

run_case() {
  local name="$1"
  local installed="$2"
  local floor="$3"
  local expected="$4"
  local hash_check="${5:-no}"
  local case_dir="${work_dir}/${name}"
  local repo="${case_dir}/repo"
  local log="${case_dir}/run.log"
  mkdir -p "${repo}/.github/scripts" "${case_dir}/moonhome/bin"
  tr -d '\r' < "${installer}" > "${repo}/.github/scripts/install-toolchain.sh"
  printf '%s\n' "${verified_release}" > "${repo}/.moonbit-version"
  printf '%s\n' "${floor}" > "${repo}/.moonc-minimum"
  cat > "${case_dir}/moonhome/bin/moon" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "version" && "${2:-}" == "--all" ]]; then
  printf 'moon %s (fake)\n' "${FAKE_MOON_VERSION:-0.1.20261126}"
  printf 'moonc v%s\n' "${FAKE_MOONC_VERSION:?FAKE_MOONC_VERSION required}"
  printf 'moonrun %s (fake)\n' "${FAKE_MOON_VERSION:-0.1.20261126}"
  exit 0
fi
echo "unexpected fake moon invocation: $*" >&2
exit 64
EOF
  chmod +x "${case_dir}/moonhome/bin/moon"

  local rc=0
  env -u GITHUB_PATH \
    MOON_HOME="${case_dir}/moonhome" \
    FAKE_MOON_VERSION="${verified_release}" \
    FAKE_MOONC_VERSION="${installed}" \
    bash "${repo}/.github/scripts/install-toolchain.sh" > "${log}" 2>&1 || rc=$?

  checks=$((checks + 1))
  if [[ "${rc}" != "${expected}" ]]; then
    echo "FAIL ${name}: installed=${installed} floor=${floor} expected=${expected} actual=${rc}"
    sed -n '1,20p' "${log}" | sed 's/^/  /'
    failures=$((failures + 1))
    return
  fi
  if [[ "${hash_check}" == "yes" ]] && ! grep -Fq "moonc v${installed}" "${log}"; then
    echo "FAIL ${name}: build metadata missing from diagnostic output"
    failures=$((failures + 1))
    return
  fi
  echo "ok ${name}: ${installed} vs ${floor} -> ${rc}"
}

# Original compiler-floor vectors from the independent review.
run_case rc0_floor_rc1 1.0.0-rc0 v1.0.0-rc1 1
run_case rc1_floor_rc1 1.0.0-rc1 v1.0.0-rc1 0
run_case rc2_floor_rc1 1.0.0-rc2 v1.0.0-rc1 0
run_case release_floor_rc1 1.0.0 v1.0.0-rc1 0
run_case patch_floor_rc1 1.0.1 v1.0.0-rc1 0

# Build metadata does not affect precedence and stays in diagnostics.
run_case rc1_hash_floor_rc1 '1.0.0-rc1+3c0520448' v1.0.0-rc1 0 yes
run_case rc0_hash_floor_rc1 '1.0.0-rc0+3c0520448' v1.0.0-rc1 1 yes
run_case release_hash_floor_rc1 '1.0.0+abc123' v1.0.0-rc1 0 yes
run_case rc1_hash_floor_rc1_hash '1.0.0-rc1+3c0520448' 'v1.0.0-rc1+deadbeef' 0 yes

# A prerelease is older than a final release with the same numeric core.
run_case rc2_floor_release 1.0.0-rc2 v1.0.0 1
run_case rc1_floor_release 1.0.0-rc1 v1.0.0 1
run_case release_floor_release 1.0.0 v1.0.0 0
run_case rc2_floor_rc2 1.0.0-rc2 v1.0.0-rc2 0

# SemVer compares alphanumeric prerelease identifiers lexically.
run_case rc10_floor_rc2 1.0.0-rc10 v1.0.0-rc2 1
# Numeric prerelease identifiers compare numerically.
run_case numeric_pre_older 1.0.0-2 v1.0.0-10 1
run_case numeric_pre_newer 1.0.0-10 v1.0.0-2 0

echo "checks=${checks} failures=${failures}"
if (( failures > 0 )); then
  exit 1
fi
