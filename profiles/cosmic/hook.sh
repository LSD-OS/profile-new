# Profile-specific chroot hook for COSMIC
enable_openrc_services ananicy-cpp scx_loader cosmic-greeter cosmic-greeter-daemon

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

echo "==> Configurando grupos do usuário cosmic-greeter..."
for grp in video input seat; do
    getent group "$grp" >/dev/null 2>&1 && gpasswd -a cosmic-greeter "$grp" 2>/dev/null || true
done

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
