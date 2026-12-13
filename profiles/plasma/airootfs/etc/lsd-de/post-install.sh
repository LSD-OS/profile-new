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
        echo "  -> Aplicando layout de teclado no KDE Plasma instalado: model=${XKB_MODEL}, layout=${XKB_LAYOUT}, variant=${XKB_VARIANT}, options=${XKB_OPTIONS}"
        write_kxkbrc() {
            local target="$1"
            local opts="$XKB_OPTIONS"
            local reset_old="false"
            local target_dir tmp_file

            # Preserva Options= já gravadas pelo módulo keyboard (kwin: true) do Calamares
            if [ -z "$opts" ] && [ -f "$target" ]; then
                opts=$(awk '
                    /^\[Layout\][[:space:]]*$/ { in_layout=1; next }
                    /^\[/ { in_layout=0 }
                    in_layout && /^Options=/ { sub(/^Options=/, ""); print; exit }
                ' "$target" || true)
            fi
            [ -n "$opts" ] && reset_old="true"

            target_dir=$(dirname "$target")
            mkdir -p "$target_dir"
            tmp_file=$(mktemp "${target_dir}/.kxkbrc.tmp.XXXXXX")
            _ACTIVE_TMP_FILE="$tmp_file"
            trap 'rm -f -- "${_ACTIVE_TMP_FILE:-}"' EXIT

            if [ -f "$target" ]; then
                awk \
                    -v layout="$XKB_LAYOUT" \
                    -v model="$XKB_MODEL" \
                    -v variant="$XKB_VARIANT" \
                    -v opts="$opts" \
                    -v reset_old="$reset_old" '
                    function emit_missing() {
                        if (!seen_display) print "DisplayNames="
                        if (!seen_layout) print "LayoutList=" layout
                        if (!seen_model) print "Model=" model
                        if (opts != "" && !seen_options) print "Options=" opts
                        if (!seen_reset) print "ResetOldOptions=" reset_old
                        if (!seen_use) print "Use=true"
                        if (!seen_variant) print "VariantList=" variant
                    }
                    BEGIN {
                        in_layout = 0; found_layout = 0
                        seen_display = 0; seen_layout = 0; seen_model = 0
                        seen_options = 0; seen_reset = 0; seen_use = 0; seen_variant = 0
                    }
                    /^\[Layout\][[:space:]]*$/ {
                        in_layout = 1
                        found_layout = 1
                        print
                        next
                    }
                    /^\[/ {
                        if (in_layout) {
                            emit_missing()
                            in_layout = 0
                        }
                        print
                        next
                    }
                    in_layout {
                        if ($0 ~ /^DisplayNames=/) { seen_display = 1; print; next }
                        if ($0 ~ /^LayoutList=/)   { seen_layout = 1;  print "LayoutList=" layout; next }
                        if ($0 ~ /^Model=/)        { seen_model = 1;   print "Model=" model; next }
                        if ($0 ~ /^Options=/)      {
                            seen_options = 1
                            if (opts != "") print "Options=" opts
                            else print
                            next
                        }
                        if ($0 ~ /^ResetOldOptions=/) { seen_reset = 1; print "ResetOldOptions=" reset_old; next }
                        if ($0 ~ /^Use=/)          { seen_use = 1;     print "Use=true"; next }
                        if ($0 ~ /^VariantList=/)  { seen_variant = 1; print "VariantList=" variant; next }
                        print
                        next
                    }
                    { print }
                    END {
                        if (in_layout) {
                            emit_missing()
                        } else if (!found_layout) {
                            print "[Layout]"
                            emit_missing()
                        }
                    }
                ' "$target" > "$tmp_file"
            else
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
                } > "$tmp_file"
            fi

            chmod 0644 "$tmp_file"
            mv -f "$tmp_file" "$target"
            _ACTIVE_TMP_FILE=""
            trap - EXIT
        }

        write_kxkbrc "${SYSROOT}/etc/skel/.config/kxkbrc"

        shopt -s nullglob
        for udir in "${SYSROOT}"/home/*; do
            [ -d "$udir" ] || continue
            uname=$(basename "$udir")
            if [ "$uname" != "liveuser" ] && user_exists_in_target "$uname"; then
                write_kxkbrc "${udir}/.config/kxkbrc"
                uid_gid=$(target_user_uid_gid "$uname")
                if [ -n "$uid_gid" ]; then
                    chown "$uid_gid" "${udir}/.config" "${udir}/.config/kxkbrc" 2>/dev/null || true
                fi
            fi
        done
        shopt -u nullglob
    fi
fi

exit 0
