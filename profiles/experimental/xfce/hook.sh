# Profile-specific chroot hook for XFCE (experimental)
enable_openrc_services ananicy-cpp scx_loader lightdm

echo "==> Configurando grupo autologin para o LightDM..."
groupadd -r autologin 2>/dev/null || true
getent group autologin >/dev/null 2>&1 && gpasswd -a liveuser autologin 2>/dev/null || true

if [ -d /etc/skel/.config/xfce4 ]; then
    cp -a /etc/skel/.config/xfce4 /home/liveuser/.config/ 2>/dev/null || true
fi
