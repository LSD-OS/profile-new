#!/usr/bin/env bash
set -euo pipefail

# Accept airootfs path as first argument or env variable
airootfs="${1:-${AIROOTFS:-}}"

if [[ -z "$airootfs" ]]; then
    # Fallback: try to detect from script location
    script_path=$(readlink -f "${0%/*}")
    airootfs="${script_path}/work/x86_64/airootfs"
fi

if [[ ! -d "$airootfs" ]]; then
    echo "ERROR: airootfs not found at: $airootfs" >&2
    exit 1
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

echo "==> Configurando keymap padrão (US)..."
echo "KEYMAP=us" > /etc/vconsole.conf

echo "==> Habilitando serviços essenciais do OpenRC..."
enable_openrc_services dbus elogind NetworkManager bluetooth bluetoothd chrony plasmalogin power-profiles-daemon haveged

echo "==> Desabilitando agetty na tty1 para evitar disputa com o Plasma Login Manager..."
rc-update del agetty.tty1 default 2>/dev/null || rm -f /etc/runlevels/default/agetty.tty1 /etc/runlevels/boot/agetty.tty1 2>/dev/null || true

echo "==> Configurando NetworkManager dispatcher para OpenRC..."
mkdir -p /etc/NetworkManager/dispatcher.d
cat > /etc/NetworkManager/dispatcher.d/10-openrc-status << 'DISPATCHER_EOF'
#!/bin/sh
# NetworkManager dispatcher script to update openrc network status
# This runs when network interfaces go up/down

IFACE="$1"
ACTION="$2"

case "$ACTION" in
    up|vpn-up)
        # Mark network as up for openrc
        rc-service networking status >/dev/null 2>&1 && rc-service networking restart >/dev/null 2>&1 || true
        # Update openrc network status file
        touch /run/openrc/network-up
        ;;
    down|vpn-down)
        # Check if any interface is still up
        if ! ip link show up | grep -q "UP"; then
            rm -f /run/openrc/network-up
        fi
        ;;
esac

exit 0
DISPATCHER_EOF
chmod +x /etc/NetworkManager/dispatcher.d/10-openrc-status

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