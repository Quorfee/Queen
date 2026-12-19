#!/usr/bin/env bash
set -euo pipefail

# Reproducible Android build script for Queen of the Nile.
# Usage:
#   ./scripts/export_android.sh debug
#   ANDROID_KEYSTORE_PATH=/secure/queen-release.keystore \
#   ANDROID_KEYSTORE_USER=quorfee \
#   ANDROID_KEYSTORE_PASSWORD=... \
#   ./scripts/export_android.sh release

MODE="${1:-debug}"
GODOT_BIN="${GODOT_BIN:-godot}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${REPO_ROOT}/build/android"

mkdir -p "${OUT_DIR}"

if [[ "${MODE}" == "debug" ]]; then
  echo "Exporting Android Debug APK..."
  "${GODOT_BIN}" --headless --path "${REPO_ROOT}" \
    --export-debug "Android (Debug APK)" "${OUT_DIR}/queen-of-the-nile-debug.apk"
  echo "Built: ${OUT_DIR}/queen-of-the-nile-debug.apk"
elif [[ "${MODE}" == "release" ]]; then
  : "${ANDROID_KEYSTORE_PATH:?Set ANDROID_KEYSTORE_PATH to your external release keystore}"
  : "${ANDROID_KEYSTORE_USER:?Set ANDROID_KEYSTORE_USER to your keystore key alias}"
  : "${ANDROID_KEYSTORE_PASSWORD:?Set ANDROID_KEYSTORE_PASSWORD to your keystore password}"

  if [[ ! -f "${ANDROID_KEYSTORE_PATH}" ]]; then
    echo "Keystore not found at: ${ANDROID_KEYSTORE_PATH}" >&2
    exit 1
  fi

  CRED_FILE="${REPO_ROOT}/export_credentials.cfg"
  cleanup() { rm -f "${CRED_FILE}"; }
  trap cleanup EXIT

  cat > "${CRED_FILE}" <<EOF
[preset.0.options]
keystore/release="${ANDROID_KEYSTORE_PATH}"
keystore/release_user="${ANDROID_KEYSTORE_USER}"
keystore/release_password="${ANDROID_KEYSTORE_PASSWORD}"
EOF

  echo "Exporting signed Android Google Play AAB..."
  "${GODOT_BIN}" --headless --path "${REPO_ROOT}" \
    --export-release "Android (Google Play AAB)" "${OUT_DIR}/queen-of-the-nile-release.aab"
  echo "Built: ${OUT_DIR}/queen-of-the-nile-release.aab"
else
  echo "Unknown mode '${MODE}'. Use 'debug' or 'release'." >&2
  exit 1
fi
