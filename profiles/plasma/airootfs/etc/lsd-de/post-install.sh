#!/usr/bin/env bash
# Hook pós-instalação específico do KDE Plasma (executado pelo /usr/bin/lsd-install-helper)
# Sincroniza o layout de teclado escolhido no Calamares (/etc/X11/xorg.conf.d/00-keyboard.conf)
# com o kxkbrc do KDE Plasma para /etc/skel e usuários criados, preservando XkbOptions.
set -euo pipefail

SYSROOT="${LSD_SYSROOT:-}"
SYSROOT="${SYSROOT%/}"

user_exists_in_target() {
    local uname="$1"
    if [ -n "$SYSROOT" ]; then
        grep -q "^${uname}:" "${SYSROOT}/etc/passwd" 2>/dev/null
    else
        id "$uname" >/dev/null 2>&1
    fi
}

XORG_KBD="${SYSROOT}/etc/X11/xorg.conf.d/00-keyboard.conf"

if [ -f "$XORG_KBD" ]; then
    XKB_MODEL=$(awk -F'"' '/Option[[:space:]]+"XkbModel"/ {print $4; exit}' "$XORG_KBD" || true)
    XKB_LAYOUT=$(awk -F'"' '/Option[[:space:]]+"XkbLayout"/ {print $4; exit}' "$XORG_KBD" || true)
    XKB_VARIANT=$(awk -F'"' '/Option[[:space:]]+"XkbVariant"/ {print $4; exit}' "$XORG_KBD" || true)
    XKB_OPTIONS=$(awk -F'"' '/Option[[:space:]]+"XkbOptions"/ {print $4; exit}' "$XORG_KBD" || true)
    [ -z "$XKB_MODEL" ] && XKB_MODEL="pc105"

    if [ -n "$XKB_LAYOUT" ]; then
        echo "  -> Aplicando layout de teclado no KDE Plasma instalado: model=${XKB_MODEL}, layout=${XKB_LAYOUT}, variant=${XKB_VARIANT}, options=${XKB_OPTIONS}"
        write_kxkbrc() {
            local target="$1"
            local opts="$XKB_OPTIONS"
            local reset_old="false"

            # Preserva Options= já gravadas pelo módulo keyboard (kwin: true) do Calamares
            if [ -z "$opts" ] && [ -f "$target" ]; then
                opts=$(awk -F'=' '/^Options=/ {sub(/^Options=/, ""); print; exit}' "$target" || true)
            fi
            [ -n "$opts" ] && reset_old="true"

            mkdir -p "$(dirname "$target")"
            {
                echo "[Layout]"
                echo "DisplayNames="
                echo "LayoutList=${XKB_LAYOUT}"
                echo "Model=${XKB_MODEL}"
                if [ -n "$opts" ]; then
                    echo "Options=${opts}"
                fi
                echo "ResetOldOptions=${reset_old}"
                echo "Use=true"
                echo "VariantList=${XKB_VARIANT}"
            } > "$target"
        }

        write_kxkbrc "${SYSROOT}/etc/skel/.config/kxkbrc"

        shopt -s nullglob
        for udir in "${SYSROOT}"/home/*; do
            [ -d "$udir" ] || continue
            uname=$(basename "$udir")
            if [ "$uname" != "liveuser" ] && user_exists_in_target "$uname"; then
                write_kxkbrc "${udir}/.config/kxkbrc"
                if [ -z "$SYSROOT" ]; then
                    chown "${uname}:${uname}" "${udir}/.config" "${udir}/.config/kxkbrc" 2>/dev/null || true
                fi
            fi
        done
        shopt -u nullglob
    fi
fi

exit 0
