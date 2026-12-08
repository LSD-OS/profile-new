#!/usr/bin/env bash
# Merge base/ + profiles/<profile>/ into a self-contained mkarchiso staging directory.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

if [[ $# -lt 2 ]]; then
    echo "Uso: $0 <profile> <stage_dir>" >&2
    exit 1
fi

PROFILE="${1#profiles/}"
PROFILE="${PROFILE%/}"
STAGE_DIR="$2"

BASE_DIR="${REPO_ROOT}/base"
PROFILE_DIR="${REPO_ROOT}/profiles/${PROFILE}"

if [[ ! -d "${BASE_DIR}" ]]; then
    echo "::error:: Diretório base não encontrado em ${BASE_DIR}" >&2
    exit 1
fi

if [[ ! -d "${PROFILE_DIR}" ]] || [[ ! -f "${PROFILE_DIR}/profiledef.sh" ]]; then
    echo "::error:: Perfil '${PROFILE}' não encontrado em ${PROFILE_DIR}" >&2
    echo "Perfis disponíveis:" >&2
    for d in "${REPO_ROOT}"/profiles/*/ "${REPO_ROOT}"/profiles/experimental/*/; do
        [[ -f "${d}profiledef.sh" ]] && printf '  %s\n' "${d#"${REPO_ROOT}/profiles/"}" | sed 's:/$::' >&2
    done
    exit 1
fi

rm -rf "${STAGE_DIR}"
mkdir -p "${STAGE_DIR}"

# 1. Copy base layer preserving symlinks and permissions
cp -a "${BASE_DIR}/." "${STAGE_DIR}/"

# 2. Overlay profile-specific airootfs, limine, and optional pacman.conf
if [[ -d "${PROFILE_DIR}/airootfs" ]]; then
    cp -a "${PROFILE_DIR}/airootfs/." "${STAGE_DIR}/airootfs/"
fi
if [[ -d "${PROFILE_DIR}/limine" ]]; then
    mkdir -p "${STAGE_DIR}/limine"
    cp -a "${PROFILE_DIR}/limine/." "${STAGE_DIR}/limine/"
fi
if [[ -f "${PROFILE_DIR}/pacman.conf" ]]; then
    cp -a "${PROFILE_DIR}/pacman.conf" "${STAGE_DIR}/pacman.conf"
fi

# 3. Merge profiledef.sh (base + profile overrides/extensions)
{
    cat "${BASE_DIR}/profiledef.sh"
    echo ""
    echo "# --- Profile overrides (${PROFILE}) ---"
    cat "${PROFILE_DIR}/profiledef.sh"
} > "${STAGE_DIR}/profiledef.sh"

# 4. Merge packages.x86_64 (base + profile extras, deduplicated)
awk '
    /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
    {
        gsub(/^[[:space:]]+|[[:space:]]+$/, "")
        if (!seen[$0]++) print $0
    }
' "${BASE_DIR}/packages.x86_64" "${PROFILE_DIR}/packages.x86_64" > "${STAGE_DIR}/packages.x86_64"

# 5. Copy optional profile chroot hook
if [[ -f "${PROFILE_DIR}/hook.sh" ]]; then
    cp -a "${PROFILE_DIR}/hook.sh" "${STAGE_DIR}/profile_hook.sh"
fi

chmod +x "${STAGE_DIR}/run_before_squashfs.sh"
