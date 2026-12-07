#!/usr/bin/env bash
set -e

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$script_dir"

echo "==> Limpando diretórios work/ e out/ de kde-plasma..."
sudo rm -rf out work 2>/dev/null || true
echo "==> Limpeza concluída."
