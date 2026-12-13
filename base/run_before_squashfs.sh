#!/usr/bin/env bash
set -euo pipefail

script_path="$(readlink -f "${0%/*}")"

# Accept airootfs path as first argument, fallback to computed path for backwards compatibility
airootfs="${1:-}"
if [[ -z "${airootfs}" ]]; then
    work_dir="work"
    airootfs="${script_path}/${work_dir}/x86_64/airootfs"
fi

arch_chroot() {
    arch-chroot "${airootfs}" /bin/bash -c "${1}"
}

do_merge() {
    local has_profile_hook=0
    if [[ -f "${script_path}/profile_hook.sh" ]]; then
        install -m 755 "${script_path}/profile_hook.sh" "${airootfs}/tmp/profile_hook.sh"
        has_profile_hook=1
    fi

    arch_chroot "$(cat << 'EOF'
set -euo pipefail

enable_openrc_services() {
    mkdir -p /etc/runlevels/default
    for s in "$@"; do
        if [ -e "/etc/init.d/$s" ]; then
            rc-update add "$s" default 2>/dev/null || ln -sfv "/etc/init.d/$s" "/etc/runlevels/default/$s"
        else
            echo "Aviso: Serviço $s não encontrado em /etc/init.d/"
        fi
    done
}

echo "==> Limpando keyring do pacman para geração única no boot live/instalação..."
rm -rf /etc/pacman.d/gnupg
enable_openrc_services lsd-pacman-init

echo "==> Gerando machine-id..."
rm -f /etc/machine-id && dbus-uuidgen --ensure=/etc/machine-id

echo "==> Gerando locales UTF-8 na LiveISO para troca de idioma ao vivo..."
if [ -f /etc/locale.gen ]; then
    for loc in \
        en_US.UTF-8 en_GB.UTF-8 \
        pt_BR.UTF-8 pt_PT.UTF-8 \
        es_ES.UTF-8 es_MX.UTF-8 \
        fr_FR.UTF-8 de_DE.UTF-8 it_IT.UTF-8 \
        ja_JP.UTF-8 ko_KR.UTF-8 ru_RU.UTF-8 \
        zh_CN.UTF-8 zh_TW.UTF-8 \
        pl_PL.UTF-8 nl_NL.UTF-8 tr_TR.UTF-8 uk_UA.UTF-8; do
        sed -i -E "s/^#[[:space:]]*(${loc}[[:space:]]+UTF-8)/\1/" /etc/locale.gen
    done
    locale-gen
fi

echo "==> Configurando /etc/lsb-release e /usr/lib/os-release personalizados..."
cat > /etc/lsb-release << 'LSB_EOF'
DISTRIB_ID=LSD_OS
DISTRIB_RELEASE=rolling
DISTRIB_DESCRIPTION="LSD_OS!"
LSB_EOF
if [ -f /etc/os-release ]; then
    cp -f /etc/os-release /usr/lib/os-release
fi
rm -f /etc/artix-release

echo "==> Removendo atalhos padrão do Calamares Artix (mantendo apenas o do LSD_OS)..."
rm -f /usr/share/applications/calamares.desktop /usr/share/applications/calamares-config-switcher.desktop

echo "==> Habilitando serviços essenciais do OpenRC..."
if [ -e /etc/init.d/elogind ]; then
    mkdir -p /etc/runlevels/boot
    rc-update add elogind boot 2>/dev/null || ln -sfv /etc/init.d/elogind /etc/runlevels/boot/elogind
fi
enable_openrc_services dbus NetworkManager bluetoothd chrony cronie metalog lsd-zram earlyoom power-profiles-daemon local

echo "==> Configurando rotação enxuta no metalog..."
if [ -f /etc/metalog.conf ]; then
    sed -i 's/^#\?maxsize\s*=.*/maxsize = 1048576/' /etc/metalog.conf
    sed -i 's/^#\?maxfiles\s*=.*/maxfiles = 3/' /etc/metalog.conf
fi

echo "==> Configurando rc_parallel e cgroups v2 (unified) no OpenRC e MAKEFLAGS no makepkg.conf..."
sed -i 's/^#\?rc_parallel=.*/rc_parallel="YES"/' /etc/rc.conf
if grep -qE '^#?rc_cgroup_mode=' /etc/rc.conf; then
    sed -i 's/^#\?rc_cgroup_mode=.*/rc_cgroup_mode="unified"/' /etc/rc.conf
else
    printf '\nrc_cgroup_mode="unified"\n' >> /etc/rc.conf
fi
sed -i 's/^#\?MAKEFLAGS=.*/MAKEFLAGS="-j$(nproc)"/' /etc/makepkg.conf

echo "==> Desabilitando agetty na tty1 para evitar disputa com o display manager..."
rc-update del agetty.tty1 default 2>/dev/null || rm -f /etc/runlevels/default/agetty.tty1 /etc/runlevels/boot/agetty.tty1 2>/dev/null || true

echo "==> Configurando grupos do usuário liveuser..."
for grp in users adm lp power video render input seat network storage wheel audio realtime sys optical scanner rfkill uucp; do
    getent group "$grp" >/dev/null 2>&1 && gpasswd -a liveuser "$grp" 2>/dev/null || true
done

mkdir -p /home/liveuser/.config

if [ -f /tmp/profile_hook.sh ]; then
    echo "==> Executando hook específico do perfil..."
    # shellcheck source=/dev/null
    source /tmp/profile_hook.sh
    rm -f /tmp/profile_hook.sh
fi

echo "==> Configurando Flathub (--system) e baixando catálogo AppStream..."
if command -v flatpak >/dev/null 2>&1; then
    flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || true
    flatpak update --system --appstream -y || echo "Aviso: Não foi possível baixar o AppStream do Flathub durante o build."
fi
chown -R liveuser:liveuser /home/liveuser
echo "==> Chroot pós-configuração concluído com sucesso."
EOF
)"

    if [[ "${has_profile_hook}" -eq 1 ]]; then
        rm -f "${airootfs}/tmp/profile_hook.sh"
    fi
}

do_merge
