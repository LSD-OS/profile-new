#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
PROFILE="${1:-plasma}"
PROFILE="${PROFILE#profiles/}"
PROFILE="${PROFILE%/}"

if [[ -z "${PROFILE}" ]] || [[ ! "${PROFILE}" =~ ^[a-zA-Z0-9_-]+(/[a-zA-Z0-9_-]+)*$ ]] || [[ "${PROFILE}" == *".."* ]]; then
    echo "::error:: Nome de perfil inválido: '${1:-}'" >&2
    exit 1
fi

PROFILES_ROOT="$(realpath -- "${REPO_ROOT}/profiles")"
PROFILE_DIR="$(realpath -m -- "${PROFILES_ROOT}/${PROFILE}")"

if [[ "${PROFILE_DIR}" != "${PROFILES_ROOT}/"* ]] || [[ ! -d "${PROFILE_DIR}" ]] || [[ ! -f "${PROFILE_DIR}/profiledef.sh" ]]; then
    echo "::error:: Perfil '${PROFILE}' não encontrado em ${PROFILE_DIR}" >&2
    echo "Perfis disponíveis:" >&2
    for d in "${REPO_ROOT}"/profiles/*/ "${REPO_ROOT}"/profiles/experimental/*/; do
        [ -f "${d}profiledef.sh" ] && printf '%s\n' "${d#"${REPO_ROOT}/profiles/"}" | sed 's:/$::' >&2
    done
    exit 1
fi

echo "==> Construindo imagem Docker de build (lsd-builder)..."
# Contexto restrito apenas à pasta tools/docker (sem enviar o repositório inteiro)
sudo docker build --pull -t lsd-builder -f "${SCRIPT_DIR}/Dockerfile" "${SCRIPT_DIR}"

USER_UID="${SUDO_UID:-$(id -u)}"
USER_GID="${SUDO_GID:-$(id -g)}"

mkdir -p "${REPO_ROOT}/out"

echo "==> Compilando profile '${PROFILE}' via container Docker (com cache pacman e volume de trabalho dedicados)..."
sudo docker run --rm \
    --cap-add=SYS_ADMIN \
    --security-opt apparmor=unconfined \
    --security-opt seccomp=unconfined \
    --security-opt label=disable \
    -e USER_UID="${USER_UID}" \
    -e USER_GID="${USER_GID}" \
    -e PROFILE="${PROFILE}" \
    -v "${REPO_ROOT}:/build" \
    -v lsd-pacman-cache:/var/cache/pacman/pkg \
    -v lsd-build-work:/work \
    -w /build \
    lsd-builder -c '
        set -euo pipefail
        STAGE_DIR="$(mktemp -d /work/lsd-stage.XXXXXX)"
        WORK_DIR="$(mktemp -d /work/lsd-work.XXXXXX)"

        cleanup() {
            findmnt -Rno TARGET "${WORK_DIR}" 2>/dev/null | tac | xargs -r -d "\n" umount -l -- 2>/dev/null || true
            rm -rf --one-file-system -- "${STAGE_DIR}" "${WORK_DIR}" 2>/dev/null || true
            chown -R "${USER_UID}:${USER_GID}" /build/out 2>/dev/null || true
        }
        trap cleanup EXIT
        trap "exit 130" INT
        trap "exit 143" TERM

        echo "==> Fazendo merge de base/ + profiles/${PROFILE}/ em ${STAGE_DIR}..."
        /build/tools/stage_profile.sh "${PROFILE}" "${STAGE_DIR}"

        echo "==> Executando mkarchiso para o profile ${PROFILE}..."
        /build/tools/mkarchiso -v -w "${WORK_DIR}" -o /build/out "${STAGE_DIR}"
        echo "==> Build finalizada com sucesso! ISO gerada em out/"
    '
