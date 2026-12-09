# Profile-specific chroot hook for COSMIC
enable_openrc_services ananicy-cpp scx_loader cosmic-greeter cosmic-greeter-daemon

echo "==> Desativando cosmic-initial-setup para liveuser via override XDG em ~/.config/autostart..."
if [ -f /etc/skel/.config/autostart/com.system76.CosmicInitialSetup.desktop ]; then
    install -d -m 0755 /home/liveuser/.config/autostart
    install -m 0644 /etc/skel/.config/autostart/com.system76.CosmicInitialSetup.desktop \
        /home/liveuser/.config/autostart/com.system76.CosmicInitialSetup.desktop
fi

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
