#!/usr/bin/env bash
set -euo pipefail

# Accept airootfs path as first argument, fallback to computed path for backwards compatibility
airootfs="${1:-}"
if [[ -z "${airootfs}" ]]; then
    script_path=$(readlink -f "${0%/*}")
    work_dir="work"
    airootfs="${script_path}/${work_dir}/x86_64/airootfs"
fi

arch_chroot() {
    arch-chroot "${airootfs}" /bin/bash -c "${1}"
}

do_merge() {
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

echo "==> Inicializando keyring do pacman..."
rm -rf /etc/pacman.d/gnupg
rc-update del pacman-init default 2>/dev/null || rm -f /etc/runlevels/default/pacman-init || true
rc-update del gnupg-mount default 2>/dev/null || rm -f /etc/runlevels/default/gnupg-mount || true
rm -f /etc/init.d/pacman-init /etc/init.d/gnupg-mount
pacman-key --init && pacman-key --populate lsd archlinux artix chaotic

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
enable_openrc_services dbus elogind NetworkManager bluetooth bluetoothd chrony cronie metalog zramen earlyoom ananicy-cpp scx_loader cosmic-greeter cosmic-greeter-daemon power-profiles-daemon lsd-vm-tune

echo "==> Configurando rotação enxuta no metalog..."
if [ -f /etc/metalog.conf ]; then
    sed -i 's/^#\?maxsize\s*=.*/maxsize = 1048576/' /etc/metalog.conf
    sed -i 's/^#\?maxfiles\s*=.*/maxfiles = 3/' /etc/metalog.conf
fi

echo "==> Configurando rc_parallel no OpenRC e MAKEFLAGS no makepkg.conf..."
sed -i 's/^#\?rc_parallel=.*/rc_parallel="YES"/' /etc/rc.conf
sed -i 's/^#\?MAKEFLAGS=.*/MAKEFLAGS="-j$(nproc)"/' /etc/makepkg.conf

echo "==> Desabilitando agetty na tty1 para evitar disputa com o cosmic-greeter..."
rc-update del agetty.tty1 default 2>/dev/null || rm -f /etc/runlevels/default/agetty.tty1 /etc/runlevels/boot/agetty.tty1 2>/dev/null || true

echo "==> Desativando cosmic-initial-setup..."
rm -f /etc/xdg/autostart/com.system76.CosmicInitialSetup.desktop
cat << 'INIT_SETUP_EOF' > /etc/xdg/autostart/com.system76.CosmicInitialSetup.desktop
[Desktop Entry]
Type=Application
Name=COSMIC Initial Setup
Exec=true
Hidden=true
NoDisplay=true
OnlyShowIn=COSMIC
INIT_SETUP_EOF

echo "==> Configurando grupos do usuário liveuser e cosmic-greeter..."
for grp in users adm lp power video network storage wheel audio realtime sys optical scanner rfkill uucp; do
    getent group "$grp" >/dev/null 2>&1 && gpasswd -a liveuser "$grp" 2>/dev/null || true
done
for grp in video input seat; do
    getent group "$grp" >/dev/null 2>&1 && gpasswd -a cosmic-greeter "$grp" 2>/dev/null || true
done

mkdir -p /home/liveuser/.config
cp -f /etc/skel/.zshrc /home/liveuser/.zshrc 2>/dev/null || true
cp -f /etc/skel/.p10k.zsh /home/liveuser/.p10k.zsh 2>/dev/null || true
if [ -f /etc/skel/.config/cosmic/com.system76.CosmicBackground/v1/all ]; then
    for bgdir in \
        /usr/share/cosmic/com.system76.CosmicBackground/v1 \
        /usr/share/cosmic/com.system76.CosmicBackground.Dark/v1 \
        /usr/share/cosmic/com.system76.CosmicBackground.Light/v1; do
        mkdir -p "$bgdir"
        cp -f /etc/skel/.config/cosmic/com.system76.CosmicBackground/v1/all "${bgdir}/all"
    done
fi
if [ -d /etc/skel/.config/cosmic ]; then
    cp -a /etc/skel/.config/cosmic /home/liveuser/.config/ 2>/dev/null || true
fi
echo "==> Configurando Flathub (--user) e baixando catálogo AppStream para liveuser e /etc/skel..."
if command -v flatpak >/dev/null 2>&1; then
    env -u XDG_DATA_HOME -u XDG_CONFIG_HOME -u XDG_CACHE_HOME HOME=/home/liveuser flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || true
    env -u XDG_DATA_HOME -u XDG_CONFIG_HOME -u XDG_CACHE_HOME HOME=/home/liveuser flatpak update --user --appstream -y || echo "Aviso: Não foi possível baixar o AppStream do Flathub durante o build."
    mkdir -p /etc/skel/.local/share
    rm -rf /etc/skel/.local/share/flatpak
    cp -a /home/liveuser/.local/share/flatpak /etc/skel/.local/share/flatpak 2>/dev/null || true
fi
chown -R liveuser:liveuser /home/liveuser
echo "==> Chroot pós-configuração concluído com sucesso."
EOF
)"
}

do_merge
