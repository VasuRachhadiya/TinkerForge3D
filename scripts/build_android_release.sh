#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${PROJECT_DIR}/builds/android"
mkdir -p "${OUT_DIR}"

export GRADLE_OPTS="${GRADLE_OPTS:--Xmx1280m -XX:MaxMetaspaceSize=384m -Dorg.gradle.daemon=false -Dorg.gradle.workers.max=1 -Dorg.gradle.jvmargs=-Xmx1280m}"
GODOT_BIN="${GODOT_BIN:-godot}"

if [[ -f "${PROJECT_DIR}/release.keystore.env" ]]; then
  set -a
  source "${PROJECT_DIR}/release.keystore.env"
  set +a
fi

MODE="${1:-debug}"
if [[ "${MODE}" == "release" ]]; then
  AAB_OUT="${OUT_DIR}/TinkerForge3D-release.aab"
  "${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --export-release "Android AAB Release" "${AAB_OUT}"
else
  AAB_OUT="${OUT_DIR}/TinkerForge3D-debug.aab"
  "${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --export-debug "Android AAB" "${AAB_OUT}"
fi

python3 "${PROJECT_DIR}/scripts/verify_aab_compliance.py" "${AAB_OUT}"
