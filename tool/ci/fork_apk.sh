#!/usr/bin/env bash
# The fork's own APK (docs/fork/README.md), in two jobs of
# .github/workflows/fork-apk.yaml: Flutter, the plugins and their build hooks
# run without the key, and the job with the key runs none of them.
#
# Usage: tool/ci/fork_apk.sh build|sign
#
#   build  writes build/fork/unsigned/app-release.apk; its version code is
#          GITHUB_RUN_NUMBER, as Android refuses an update with a lower one
#   sign   signs it into build/fork/signed/; needs FORK_KEYSTORE_BASE64 (a
#          keystore in base64) and FORK_KEY_PROPERTIES (storePassword=,
#          keyAlias= and keyPassword=, one per line)
set -euo pipefail
keystore_base64="${FORK_KEYSTORE_BASE64:-}"
key_properties="${FORK_KEY_PROPERTIES:-}"
unset FORK_KEYSTORE_BASE64 FORK_KEY_PROPERTIES

# shellcheck source=tool/ci/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
# shellcheck source=tool/ci/release_lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/release_lib.sh"
cd "$repo_root"

unsigned_dir=build/fork/unsigned
signed_dir=build/fork/signed

build() {
  local number="${GITHUB_RUN_NUMBER:?}" source_url
  source_url="https://github.com/${GITHUB_REPOSITORY:?}/tree/$(git rev-parse HEAD)"
  setup_flutter
  ci_gradle_setup
  # Every phone since about 2017; the APK for all processors is three times
  # the size.
  (cd app && VIKUNJA_APP_UNSIGNED=true flutter build apk --release --target-platform android-arm64 \
    --build-number="$number" --dart-define=SOURCE_CODE_URL="$source_url")
  mkdir -p "$unsigned_dir"
  cp app/build/app/outputs/flutter-apk/app-release.apk "${unsigned_dir}/app-release.apk"
}

sign() {
  local work unsigned="${unsigned_dir}/app-release.apk" store_password key_alias key_password name signed report
  if [[ -z "$keystore_base64" || -z "$key_properties" ]]; then
    echo "error: the repository secrets FORK_KEYSTORE_BASE64 and FORK_KEY_PROPERTIES are not both set" \
      "(docs/fork/README.md, The signing key)" >&2
    return 1
  fi
  work="$(release_work_dir)"
  # shellcheck disable=SC2064 # the directory's name now, not at the exit
  trap "rm -rf '${work}'" EXIT
  umask 077
  FORK_KEY_PROPERTIES="$key_properties" python3 -I tool/ci/key_properties.py FORK_KEY_PROPERTIES >"${work}/properties"
  {
    IFS= read -r -d '' store_password
    IFS= read -r -d '' key_alias
    IFS= read -r -d '' key_password
  } <"${work}/properties"
  github_mask "$store_password"
  github_mask "$key_password"
  if ! printf '%s' "$keystore_base64" | base64 --decode >"${work}/keystore" 2>/dev/null || [[ ! -s "${work}/keystore" ]]; then
    echo "error: FORK_KEYSTORE_BASE64 is not a keystore in base64" >&2
    return 1
  fi

  # "package: name='…' versionCode='7' versionName='1.0.0' …"
  name="$("$(build_tool aapt2)" dump badging "$unsigned" |
    sed -n "s/^package: .*versionCode='\([0-9]*\)' versionName='\([^']*\)'.*/tasks-\2-\1.apk/p")"
  signed="${signed_dir}/${name:?no version in the APK}"
  mkdir -p "$signed_dir"
  if ! report="$(FORK_STORE_PASSWORD="$store_password" FORK_KEY_PASSWORD="$key_password" \
    "$(build_tool apksigner)" sign --ks "${work}/keystore" --ks-key-alias "$key_alias" \
    --ks-pass env:FORK_STORE_PASSWORD --key-pass env:FORK_KEY_PASSWORD --v4-signing-enabled false \
    --out "$signed" "$unsigned" 2>&1)"; then
    grep -E '^(Caused by|Exception|java|Failed)' <<<"$report" >&2 || true
    echo "error: FORK_KEY_PROPERTIES does not open FORK_KEYSTORE_BASE64: check storePassword, keyAlias and" \
      "keyPassword" >&2
    return 1
  fi
  chmod 644 "$signed"

  report="$("$(build_tool apksigner)" verify --verbose --print-certs "$signed")"
  if grep -q 'CN=Android Debug' <<<"$report"; then
    echo "error: this is Android's debug key, which every computer has its own of: updates would fail" >&2
    return 1
  fi
  "$(build_tool zipalign)" -c -P 16 4 "$signed"
  grep -E 'certificate (DN|SHA-256 digest)' <<<"$report"
  echo "Signed: ${signed}"
}

case "${1:-}" in
  build | sign)
    (($# == 1)) || { echo "usage: tool/ci/fork_apk.sh build|sign" >&2; exit 2; }
    "$1"
    ;;
  *)
    echo "usage: tool/ci/fork_apk.sh build|sign" >&2
    exit 2
    ;;
esac
