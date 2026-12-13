#!/usr/bin/env bash
# Hook pós-instalação específico do Budgie (Wayland/labwc — executado pelo /usr/bin/lsd-install-helper)
# Sincroniza o layout de teclado escolhido no Calamares (/etc/X11/xorg.conf.d/00-keyboard.conf)
# com ~/.config/budgie-desktop/labwc/environment e GSettings para /etc/skel e usuários criados.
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

target_user_uid_gid() {
    local uname="$1"
    if [ -n "$SYSROOT" ]; then
        awk -F: -v u="$uname" '$1 == u {print $3 ":" $4; exit}' "${SYSROOT}/etc/passwd" 2>/dev/null
    else
        local uid gid
        uid=$(id -u "$uname" 2>/dev/null || true)
        gid=$(id -g "$uname" 2>/dev/null || true)
        if [ -n "$uid" ] && [ -n "$gid" ]; then
            printf '%s:%s\n' "$uid" "$gid"
        fi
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
        echo "  -> Aplicando layout de teclado no Budgie (labwc): model=${XKB_MODEL}, layout=${XKB_LAYOUT}, variant=${XKB_VARIANT}, options=${XKB_OPTIONS}"

        write_labwc_env() {
            local target="$1"
            local existing=""
            mkdir -p "$(dirname "$target")"
            if [ -f "$target" ]; then
                existing=$(grep -Ev '^XKB_DEFAULT_(MODEL|LAYOUT|VARIANT|OPTIONS)=' "$target" || true)
            fi
            {
                if [ -n "$existing" ]; then
                    printf '%s\n' "$existing"
                fi
                printf 'XKB_DEFAULT_MODEL=%s\n' "$XKB_MODEL"
                printf 'XKB_DEFAULT_LAYOUT=%s\n' "$XKB_LAYOUT"
                if [ -n "$XKB_VARIANT" ]; then
                    printf 'XKB_DEFAULT_VARIANT=%s\n' "$XKB_VARIANT"
                fi
                if [ -n "$XKB_OPTIONS" ]; then
                    printf 'XKB_DEFAULT_OPTIONS=%s\n' "$XKB_OPTIONS"
                fi
            } > "$target"
        }

        write_labwc_env "${SYSROOT}/etc/skel/.config/budgie-desktop/labwc/environment"

        shopt -s nullglob
        for udir in "${SYSROOT}"/home/*; do
            [ -d "$udir" ] || continue
            uname=$(basename "$udir")
            if [ "$uname" != "liveuser" ] && user_exists_in_target "$uname"; then
                write_labwc_env "${udir}/.config/budgie-desktop/labwc/environment"
                uid_gid=$(target_user_uid_gid "$uname")
                if [ -n "$uid_gid" ]; then
                    chown "$uid_gid" "${udir}/.config" 2>/dev/null || true
                    chown -R "$uid_gid" "${udir}/.config/budgie-desktop" 2>/dev/null || true
                fi
            fi
        done
        shopt -u nullglob

        # Propaga também via GSettings override para a ponte labwc e applet de teclado do Budgie
        schemas_dir="${SYSROOT}/usr/share/glib-2.0/schemas"
        if [ -d "$schemas_dir" ]; then
            IFS=',' read -r -a layouts <<< "$XKB_LAYOUT"
            IFS=',' read -r -a variants <<< "$XKB_VARIANT"
            gvariant_sources=""
            for i in "${!layouts[@]}"; do
                l="${layouts[$i]//\'/}"
                v="${variants[$i]:-}"
                v="${v//\'/}"
                [ -n "$l" ] || continue
                entry="$l"
                [ -n "$v" ] && entry="${l}+${v}"
                if [ -n "$gvariant_sources" ]; then
                    gvariant_sources+=", ('xkb', '${entry}')"
                else
                    gvariant_sources="('xkb', '${entry}')"
                fi
            done

            if [ -n "$gvariant_sources" ]; then
                {
                    echo "[org.gnome.desktop.input-sources]"
                    echo "sources=[${gvariant_sources}]"
                    if [ -n "$XKB_OPTIONS" ]; then
                        IFS=',' read -r -a opts <<< "$XKB_OPTIONS"
                        gvariant_opts=""
                        for o in "${opts[@]}"; do
                            o="${o//\'/}"
                            [ -n "$o" ] || continue
                            if [ -n "$gvariant_opts" ]; then
                                gvariant_opts+=", '${o}'"
                            else
                                gvariant_opts="'${o}'"
                            fi
                        done
                        if [ -n "$gvariant_opts" ]; then
                            echo "xkb-options=[${gvariant_opts}]"
                        fi
                    fi
                } > "${schemas_dir}/99-lsd-budgie-keyboard.gschema.override"

                if command -v glib-compile-schemas >/dev/null 2>&1; then
                    glib-compile-schemas "$schemas_dir"
                fi
            fi
        fi
    fi
fi

exit 0
