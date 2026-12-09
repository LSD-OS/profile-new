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

if [[ -z "${PROFILE}" ]] || [[ ! "${PROFILE}" =~ ^[a-zA-Z0-9_-]+(/[a-zA-Z0-9_-]+)*$ ]] || [[ "${PROFILE}" == *".."* ]]; then
    echo "::error:: Nome de perfil inválido: '${1}'" >&2
    exit 1
fi

BASE_DIR="$(realpath -- "${REPO_ROOT}/base")"
PROFILES_ROOT="$(realpath -- "${REPO_ROOT}/profiles")"
PROFILE_DIR="$(realpath -m -- "${PROFILES_ROOT}/${PROFILE}")"

if [[ ! -d "${BASE_DIR}" ]]; then
    echo "::error:: Diretório base não encontrado em ${BASE_DIR}" >&2
    exit 1
fi

if [[ "${PROFILE_DIR}" != "${PROFILES_ROOT}/"* ]] || [[ ! -d "${PROFILE_DIR}" ]] || [[ ! -f "${PROFILE_DIR}/profiledef.sh" ]]; then
    echo "::error:: Perfil '${PROFILE}' não encontrado em ${PROFILE_DIR}" >&2
    echo "Perfis disponíveis:" >&2
    for d in "${REPO_ROOT}"/profiles/*/ "${REPO_ROOT}"/profiles/experimental/*/; do
        [[ -f "${d}profiledef.sh" ]] && printf '  %s\n' "${d#"${REPO_ROOT}/profiles/"}" | sed 's:/$::' >&2
    done
    exit 1
fi

if [[ -z "${STAGE_DIR}" ]]; then
    echo "::error:: STAGE_DIR não pode ser vazio" >&2
    exit 1
fi

STAGE_DIR="$(realpath -m -- "${STAGE_DIR}")"
case "${STAGE_DIR}" in
    /|/bin|/boot|/dev|/etc|/home|/lib|/lib64|/mnt|/opt|/proc|/root|/run|/sbin|/srv|/sys|/tmp|/usr|/var)
        echo "::error:: STAGE_DIR inseguro: '${STAGE_DIR}'" >&2
        exit 1
        ;;
esac
if [[ -n "${HOME:-}" ]] && [[ "${STAGE_DIR}" == "$(realpath -m -- "${HOME}")" ]]; then
    echo "::error:: STAGE_DIR não pode ser \$HOME ('${STAGE_DIR}')" >&2
    exit 1
fi
if [[ "${REPO_ROOT}/" == "${STAGE_DIR}/"* ]] || \
   [[ "${STAGE_DIR}" == "${BASE_DIR}" ]] || [[ "${STAGE_DIR}" == "${BASE_DIR}/"* ]] || \
   [[ "${STAGE_DIR}" == "${PROFILES_ROOT}" ]] || [[ "${STAGE_DIR}" == "${PROFILES_ROOT}/"* ]] || \
   [[ "${STAGE_DIR}" == "${REPO_ROOT}/tools" ]] || [[ "${STAGE_DIR}" == "${REPO_ROOT}/tools/"* ]]; then
    echo "::error:: STAGE_DIR conflita com o repositório ('${STAGE_DIR}')" >&2
    exit 1
fi

rm -rf --one-file-system -- "${STAGE_DIR}"
mkdir -p -- "${STAGE_DIR}"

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

# 4. Merge packages.x86_64 (base + profile extras, stripping full/inline comments and deduplicating)
awk '
    {
        sub(/#.*$/, "")
        gsub(/^[[:space:]]+|[[:space:]]+$/, "")
        if ($0 != "" && !seen[$0]++) print $0
    }
' "${BASE_DIR}/packages.x86_64" "${PROFILE_DIR}/packages.x86_64" > "${STAGE_DIR}/packages.x86_64"

# 5. Copy optional profile chroot hook
if [[ -f "${PROFILE_DIR}/hook.sh" ]]; then
    cp -a "${PROFILE_DIR}/hook.sh" "${STAGE_DIR}/profile_hook.sh"
fi

chmod +x "${STAGE_DIR}/run_before_squashfs.sh"
