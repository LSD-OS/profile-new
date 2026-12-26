# Profile-specific chroot hook for MATE (legacy profile)

enable_openrc_services lightdm

echo "==> Configurando grupo autologin para o LightDM..."
groupadd -r autologin 2>/dev/null || true
getent group autologin >/dev/null 2>&1 && gpasswd -a liveuser autologin 2>/dev/null || true

echo "==> Compilando schemas GSettings (wallpaper padrão do MATE)..."
if command -v glib-compile-schemas >/dev/null 2>&1 && [ -d /usr/share/glib-2.0/schemas ]; then
    glib-compile-schemas /usr/share/glib-2.0/schemas
fi

echo "==> Desabilitando bloqueio de tela (mate-screensaver) apenas na sessão Live..."
mkdir -p /home/liveuser/.config/autostart
cat > /home/liveuser/.config/autostart/mate-screensaver.desktop << 'MATE_SS_EOF'
[Desktop Entry]
Type=Application
Name=Screensaver
Hidden=true
X-MATE-Autostart-enabled=false
MATE_SS_EOF

cat > /home/liveuser/.config/autostart/lsd-live-no-lock.desktop << 'MATE_NOLOCK_EOF'
[Desktop Entry]
Type=Application
Name=Disable Live Screen Lock
Exec=/bin/sh -c 'gsettings set org.mate.screensaver lock-enabled false; gsettings set org.mate.screensaver idle-activation-enabled false; gsettings set org.mate.power-manager sleep-display-ac 0; gsettings set org.mate.power-manager sleep-display-battery 0'
OnlyShowIn=MATE;
X-MATE-Autostart-enabled=true
MATE_NOLOCK_EOF
