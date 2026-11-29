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
pacman-key --init
pacman-key --populate archlinux artix chaotic lsd 2>/dev/null || pacman-key --populate archlinux artix

echo "==> Configurando dash como /bin/sh..."
rm -f /bin/sh
ln -sfv /bin/dash /bin/sh

echo "==> Habilitando serviços essenciais do OpenRC..."
enable_openrc_services dbus elogind NetworkManager bluetooth bluetoothd chrony cosmic-greeter cosmic-greeter-daemon power-profiles-daemon

echo "==> Desabilitando agetty na tty1 para evitar disputa com o cosmic-greeter (greetd)..."
rc-update del agetty.tty1 default 2>/dev/null || rm -f /etc/runlevels/default/agetty.tty1 /etc/runlevels/boot/agetty.tty1 2>/dev/null || true

echo "==> Configurando grupos do usuário liveuser..."
for grp in users adm lp power video network storage wheel audio realtime sys optical scanner rfkill uucp; do
    getent group "$grp" >/dev/null 2>&1 && gpasswd -a liveuser "$grp" 2>/dev/null || true
done
mkdir -p /home/liveuser
chown -R liveuser:liveuser /home/liveuser

echo "==> Chroot pós-configuração concluído com sucesso."
EOF
)"
}

do_merge
