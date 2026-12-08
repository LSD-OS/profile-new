# Profile-specific chroot hook for MATE (experimental legacy profile)

enable_openrc_services lightdm

echo "==> Configurando grupo autologin para o LightDM..."
groupadd -r autologin 2>/dev/null || true
getent group autologin >/dev/null 2>&1 && gpasswd -a liveuser autologin 2>/dev/null || true

echo "==> Compilando schemas GSettings (wallpaper padrão do MATE)..."
if command -v glib-compile-schemas >/dev/null 2>&1 && [ -d /usr/share/glib-2.0/schemas ]; then
    glib-compile-schemas /usr/share/glib-2.0/schemas
fi
