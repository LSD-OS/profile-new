#!/usr/bin/env bash

iso_name="LSD_OS"
iso_label="LSD_OS_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="LSD-OS"
iso_application="LSD-OS"
iso_version="PLASMA"
install_dir="lsd"
buildmodes=('iso')
bootmodes=('uefi.limine')
arch="x86_64"
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '15' '-b' '1M')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/etc/gshadow"]="0:0:400"
  ["/etc/sudoers"]="0:0:440"
  ["/etc/NetworkManager/system-connections/"]="0:0:700"
  ["/etc/NetworkManager/system-connections/ethernet.nmconnection"]="0:0:600"
  ["/etc/lsd-de/post-install.sh"]="0:0:755"
  ["/usr/local/bin/lsd-kde-set-wallpaper"]="0:0:755"
)
