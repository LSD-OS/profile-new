# Profile-specific chroot hook for Budgie
enable_openrc_services ananicy-cpp scx_loader sddm

echo "==> Compilando schemas GSettings (wallpaper e terminal padrão do Budgie)..."
if command -v glib-compile-schemas >/dev/null 2>&1 && [ -d /usr/share/glib-2.0/schemas ]; then
    glib-compile-schemas /usr/share/glib-2.0/schemas
fi
