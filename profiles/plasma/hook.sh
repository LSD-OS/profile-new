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

echo "==> Desabilitando bloqueio automático de tela apenas na sessão Live..."
mkdir -p /home/liveuser/.config
cat > /home/liveuser/.config/kscreenlockerrc << 'PLASMA_LOCK_EOF'
[Daemon]
Autolock=false
LockOnResume=false

[Greeter][Wallpaper][org.kde.image][General]
Image=file:///usr/share/backgrounds/lsd-wallpapers/urban/white-concrete-buildings.jpg
PreviewImage=file:///usr/share/backgrounds/lsd-wallpapers/urban/white-concrete-buildings.jpg
PLASMA_LOCK_EOF
