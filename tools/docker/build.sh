#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
PROFILE="${1:-plasma}"

PROFILE_DIR="${REPO_ROOT}/${PROFILE}"

if [ ! -d "${PROFILE_DIR}" ] || [ ! -f "${PROFILE_DIR}/profiledef.sh" ]; then
    echo "::error:: Perfil '${PROFILE}' não encontrado em ${PROFILE_DIR}"
    echo "Perfis disponíveis:"
    for d in "${REPO_ROOT}"/*/ "${REPO_ROOT}"/experimental/*/; do
        [ -f "${d}profiledef.sh" ] && printf '%s\n' "${d#"${REPO_ROOT}/"}" | sed 's:/$::'
    done
    exit 1
fi

echo "==> Construindo imagem Docker de build (lsd-builder)..."
# Contexto restrito apenas à pasta tools/docker (sem enviar o repositório inteiro)
sudo docker build -t lsd-builder -f "${SCRIPT_DIR}/Dockerfile" "${SCRIPT_DIR}"

USER_UID="${SUDO_UID:-$(id -u)}"
USER_GID="${SUDO_GID:-$(id -g)}"

echo "==> Compilando profile '${PROFILE}' via container Docker..."
sudo docker run --rm --privileged \
    -e USER_UID="${USER_UID}" \
    -e USER_GID="${USER_GID}" \
    -v "${REPO_ROOT}:/build" \
    -w "/build/${PROFILE}" \
    lsd-builder -c "
        set -e
        cleanup_ownership() {
            chown -R \"\${USER_UID}:\${USER_GID}\" out work 2>/dev/null || true
        }
        trap cleanup_ownership EXIT

        echo '==> Limpando diretórios work e out anteriores...'
        rm -rf out work 2>/dev/null || true

        echo '==> Executando mkarchiso para o profile ${PROFILE}...'
        AIROOTFS=\"/build/${PROFILE}/work/x86_64/airootfs\" /build/tools/mkarchiso -v .
        echo '==> Build finalizada com sucesso! ISO gerada em ${PROFILE}/out/'
    "