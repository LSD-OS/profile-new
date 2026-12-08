#!/usr/bin/env bash
# Hook pós-instalação específico do KDE Plasma (executado pelo /usr/local/bin/lsd-configure-de)
# Sincroniza o layout de teclado escolhido no Calamares (/etc/X11/xorg.conf.d/00-keyboard.conf)
# com o kxkbrc do KDE Plasma para /etc/skel e usuários criados.
set -euo pipefail

if [ -f /etc/X11/xorg.conf.d/00-keyboard.conf ]; then
    XKB_MODEL=$(awk -F'"' '/Option[[:space:]]+"XkbModel"/ {print $4; exit}' /etc/X11/xorg.conf.d/00-keyboard.conf || true)
    XKB_LAYOUT=$(awk -F'"' '/Option[[:space:]]+"XkbLayout"/ {print $4; exit}' /etc/X11/xorg.conf.d/00-keyboard.conf || true)
    XKB_VARIANT=$(awk -F'"' '/Option[[:space:]]+"XkbVariant"/ {print $4; exit}' /etc/X11/xorg.conf.d/00-keyboard.conf || true)
    [ -z "$XKB_MODEL" ] && XKB_MODEL="pc105"

    if [ -n "$XKB_LAYOUT" ]; then
        echo "  -> Aplicando layout de teclado no KDE Plasma instalado: model=${XKB_MODEL}, layout=${XKB_LAYOUT}, variant=${XKB_VARIANT}"
        write_kxkbrc() {
            mkdir -p "$(dirname "$1")"
            cat << KXKB_EOF > "$1"
[Layout]
DisplayNames=
LayoutList=${XKB_LAYOUT}
Model=${XKB_MODEL}
ResetOldOptions=false
Use=true
VariantList=${XKB_VARIANT}
KXKB_EOF
        }

        write_kxkbrc "/etc/skel/.config/kxkbrc"
        for udir in /home/*; do
            [ -d "$udir" ] || continue
            uname=$(basename "$udir")
            if [ "$uname" != "liveuser" ] && id "$uname" >/dev/null 2>&1; then
                write_kxkbrc "${udir}/.config/kxkbrc"
                chown "${uname}:${uname}" "${udir}/.config/kxkbrc" 2>/dev/null || true
            fi
        done
    fi
fi

exit 0
