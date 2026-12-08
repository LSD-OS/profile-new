# Profile-specific chroot hook for KDE Plasma
enable_openrc_services ananicy-cpp scx_loader sddm ufw

echo "==> Configurando wallpaper padrão no tema Breeze do SDDM..."
if [ -d /usr/share/sddm/themes/breeze ]; then
    cat > /usr/share/sddm/themes/breeze/theme.conf.user << 'SDDM_BREEZE_EOF'
[General]
background=/usr/share/backgrounds/lsd-wallpapers/urban/white-concrete-buildings.jpg
type=image
SDDM_BREEZE_EOF
fi

if [ -f /etc/skel/.config/kscreenlockerrc ]; then
    cp -f /etc/skel/.config/kscreenlockerrc /home/liveuser/.config/kscreenlockerrc 2>/dev/null || true
fi
