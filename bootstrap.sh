#!/usr/bin/env bash
# ==============================================================================
# Instalador remoto de un solo comando para Fedora Workstation.
# Uso:
#   bash <(curl -fsSL https://raw.githubusercontent.com/Utech17/DotFile/main/bootstrap.sh)
# ==============================================================================

set -euo pipefail

readonly REPO_URL="https://github.com/Utech17/DotFile.git"
readonly TARGET_DIR="${DOTFILE_DIR:-$HOME/DotFile}"

ensure_git_installed() {
  if command -v git >/dev/null 2>&1; then
    return 0
  fi

  echo "[INFO] Instalando git..."
  sudo dnf install -y git
}

clone_or_update_repository() {
  if [[ -d "$TARGET_DIR/.git" ]]; then
    echo "[INFO] Actualizando repositorio existente en $TARGET_DIR..."
    git -C "$TARGET_DIR" pull --ff-only
    return 0
  fi

  echo "[INFO] Clonando $REPO_URL en $TARGET_DIR..."
  git clone "$REPO_URL" "$TARGET_DIR"
}

main() {
  ensure_git_installed
  clone_or_update_repository
  exec "$TARGET_DIR/install.sh" "$@"
}

main "$@"
