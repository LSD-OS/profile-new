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
pacman-key --populate archlinux artix chaotic 2>/dev/null || pacman-key --populate archlinux artix

# Import LSD-OS repo key explicitly (lsd-keyring package provides it)
if [ -f /usr/share/pacman/keyrings/lsd.gpg ]; then
    pacman-key --add /usr/share/pacman/keyrings/lsd.gpg
    pacman-key --lsign-key "ACED28D796B1606F89CCB0C71BE789704B4B4D36" 2>/dev/null || true
fi

echo "==> Configurando dash como /bin/sh..."
rm -f /bin/sh
ln -sfv /bin/dash /bin/sh

echo "==> Gerando machine-id válido (32 hex chars)..."
rm -f /etc/machine-id
# Generate 32 hex chars using /dev/urandom (no systemd dependency)
cat /proc/sys/kernel/random/uuid | tr -d '-' > /etc/machine-id
# Ensure it's exactly 32 hex chars
if [[ -f /etc/machine-id ]]; then
    MACHINE_ID=$(cat /etc/machine-id)
    if [[ ${#MACHINE_ID} -ne 32 ]] || [[ ! "$MACHINE_ID" =~ ^[a-f0-9]{32}$ ]]; then
        echo "Regenerating machine-id..."
        cat /proc/sys/kernel/random/uuid | tr -d '-' > /etc/machine-id
    fi
fi

echo "==> Configurando /etc/lsb-release personalizado..."
	cat > /etc/lsb-release << 'LSB_EOF'
DISTRIB_ID=LSD_OS
DISTRIB_RELEASE=rolling
DISTRIB_DESCRIPTION="LSD_OS! (COSMIC)"
LSB_EOF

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
