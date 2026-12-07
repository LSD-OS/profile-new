#!/usr/bin/env bash
set -e

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$script_dir"

echo "==> Limpando work/ e out/ anteriores..."
sudo rm -rf out work 2>/dev/null || true

echo "==> Compilando ISO LSD_OS (KDE Plasma) no host..."
sudo "${script_dir}/../tools/mkarchiso" -v .
echo "==> Build finalizada com sucesso! ISO gerada em out/"
