#!/usr/bin/env bash
# LSD_OS Profile Build Launcher
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROFILE="${1:-kde-plasma}"

exec "${ROOT_DIR}/tools/docker/build.sh" "$PROFILE"