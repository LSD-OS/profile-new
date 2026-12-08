#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
PROFILE="${1:-plasma}"
PROFILE="${PROFILE#profiles/}"
PROFILE="${PROFILE%/}"

PROFILE_DIR="${REPO_ROOT}/profiles/${PROFILE}"

if [ ! -d "${PROFILE_DIR}" ] || [ ! -f "${PROFILE_DIR}/profiledef.sh" ]; then
    echo "::error:: Perfil '${PROFILE}' não encontrado em ${PROFILE_DIR}"
    echo "Perfis disponíveis:"
    for d in "${REPO_ROOT}"/profiles/*/ "${REPO_ROOT}"/profiles/experimental/*/; do
        [ -f "${d}profiledef.sh" ] && printf '%s\n' "${d#"${REPO_ROOT}/profiles/"}" | sed 's:/$::'
    done
    exit 1
fi

echo "==> Construindo imagem Docker de build (lsd-builder)..."
# Contexto restrito apenas à pasta tools/docker (sem enviar o repositório inteiro)
sudo docker build -t lsd-builder -f "${SCRIPT_DIR}/Dockerfile" "${SCRIPT_DIR}"

USER_UID="${SUDO_UID:-$(id -u)}"
USER_GID="${SUDO_GID:-$(id -g)}"

mkdir -p "${REPO_ROOT}/out"

echo "==> Compilando profile '${PROFILE}' via container Docker (com cache pacman persistente)..."
sudo docker run --rm --privileged \
    -e USER_UID="${USER_UID}" \
    -e USER_GID="${USER_GID}" \
    -e PROFILE="${PROFILE}" \
    -v "${REPO_ROOT}:/build" \
    -v lsd-pacman-cache:/var/cache/pacman/pkg \
    -w /build \
    lsd-builder -c '
        set -euo pipefail
        STAGE_DIR="$(mktemp -d /tmp/lsd-stage.XXXXXX)"
        WORK_DIR="$(mktemp -d /tmp/lsd-work.XXXXXX)"

        cleanup() {
            rm -rf "${STAGE_DIR}" "${WORK_DIR}" 2>/dev/null || true
            chown -R "${USER_UID}:${USER_GID}" /build/out 2>/dev/null || true
        }
        trap cleanup EXIT

        echo "==> Fazendo merge de base/ + profiles/${PROFILE}/ em ${STAGE_DIR}..."
        /build/tools/stage_profile.sh "${PROFILE}" "${STAGE_DIR}"

        echo "==> Executando mkarchiso para o profile ${PROFILE}..."
        /build/tools/mkarchiso -v -w "${WORK_DIR}" -o /build/out "${STAGE_DIR}"
        echo "==> Build finalizada com sucesso! ISO gerada em out/"
    '
