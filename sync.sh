#!/usr/bin/env bash
# ==============================================================================
# Sincroniza los ajustes actuales de tu sistema hacia el repositorio DotFile.
# Uso: ./sync.sh
# ==============================================================================

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=scripts/lib/common.sh
source "$REPO_ROOT/scripts/lib/common.sh"

sync_dotfiles() {
  log_info "Sincronizando dotfiles..."
  [[ -f "$HOME/.zshenv" ]] && cp "$HOME/.zshenv" "$REPO_ROOT/dotfiles/.zshenv"
  [[ -f "$HOME/.gitconfig" ]] && cp "$HOME/.gitconfig" "$REPO_ROOT/dotfiles/.gitconfig"

  if [[ -f "$HOME/.zshrc" && ! -L "$HOME/.zshrc" ]]; then
    sed "s|${HOME}|\$HOME|g" "$HOME/.zshrc" > "$REPO_ROOT/dotfiles/.zshrc"
  fi

  local dir_name
  for dir_name in fastfetch kitty lazygit; do
    if [[ -d "$HOME/.config/$dir_name" && ! -L "$HOME/.config/$dir_name" ]]; then
      rm -rf "$REPO_ROOT/dotfiles/.config/$dir_name"
      cp -r "$HOME/.config/$dir_name" "$REPO_ROOT/dotfiles/.config/$dir_name"
    fi
  done

  if [[ -f "$HOME/.config/zsh/.zshrc" && ! -L "$HOME/.config/zsh" ]]; then
    mkdir -p "$REPO_ROOT/dotfiles/.config/zsh"
    cp "$HOME/.config/zsh/.zshrc" "$REPO_ROOT/dotfiles/.config/zsh/.zshrc"
  fi
}

sync_wallpapers() {
  if [[ -d "$HOME/.local/share/backgrounds" ]]; then
    log_info "Sincronizando fondos de pantalla..."
    mkdir -p "$REPO_ROOT/gnome/wallpapers"
    cp -u "$HOME/.local/share/backgrounds"/* "$REPO_ROOT/gnome/wallpapers"/ 2>/dev/null || true
  fi
}

sync_gnome_extensions() {
  if is_command_available gnome-extensions; then
    log_info "Exportando lista de extensiones GNOME habilitadas..."
    gnome-extensions list --enabled > "$REPO_ROOT/gnome/extensions.txt"
  fi
}

sync_gnome_dconf() {
  if ! is_command_available dconf; then
    return 0
  fi

  log_info "Exportando preferencias GNOME (dconf)..."
  local -a dconf_paths=(
    /org/gnome/desktop/interface/
    /org/gnome/desktop/background/
    /org/gnome/desktop/screensaver/
    /org/gnome/desktop/wm/preferences/
    /org/gnome/desktop/wm/keybindings/
    /org/gnome/desktop/peripherals/
    /org/gnome/desktop/input-sources/
    /org/gnome/desktop/sound/
    /org/gnome/mutter/
    /org/gnome/shell/
    /org/gnome/settings-daemon/plugins/media-keys/
    /org/gnome/nautilus/preferences/
    /org/gnome/Ptyxis/
  )

  {
    local path dump_output prefix
    for path in "${dconf_paths[@]}"; do
      dump_output="$(dconf dump "$path")"
      if [[ -n "$dump_output" ]]; then
        prefix="${path#/}"
        printf "%s\n\n" "$dump_output" \
          | sed "s|^\[/\?|[${prefix}|; s|/${prefix}|${prefix}|; s|\[${prefix}\\]|[${prefix%/}]|"
      fi
    done
  } | sed "s|${HOME}|__HOME__|g" > "$REPO_ROOT/gnome/dconf-settings.ini"
}

sync_vscode() {
  if [[ -f "$HOME/.config/Code/User/settings.json" ]]; then
    log_info "Exportando settings.json de VS Code..."
    cp "$HOME/.config/Code/User/settings.json" "$REPO_ROOT/vscode/settings.json"
  fi

  if is_command_available code; then
    log_info "Exportando extensiones de VS Code..."
    code --list-extensions | sort > "$REPO_ROOT/vscode/extensions.txt"
  fi
}

sync_flatpak_apps() {
  if is_command_available flatpak; then
    log_info "Exportando aplicaciones Flatpak (excluyendo módulo gaming)..."
    local gaming_manifest="$REPO_ROOT/packages/gaming-flatpak.txt"
    if [[ -f "$gaming_manifest" ]]; then
      flatpak list --app --columns=application \
        | grep -v '^ID ' \
        | grep -Fvx -f <(read_non_comment_lines "$gaming_manifest") \
        | sort -u > "$REPO_ROOT/packages/flatpak-apps.txt"
    else
      flatpak list --app --columns=application | grep -v '^ID ' | sort -u > "$REPO_ROOT/packages/flatpak-apps.txt"
    fi
  fi
}

sync_phonebox() {
  if [[ ! -f "$HOME/.config/PhoneBox/config.json" ]]; then
    return 0
  fi

  log_info "Exportando configuración sanitizada e iconos de PhoneBox..."
  mkdir -p "$REPO_ROOT/phonebox/icons"
  cp -u "$HOME/.config/PhoneBox/icons"/* "$REPO_ROOT/phonebox/icons"/ 2>/dev/null || true

  python3 - "$HOME/.config/PhoneBox/config.json" "$REPO_ROOT/phonebox/config.json" "$HOME" <<'PYEOF'
import json, sys

src, dst, home_dir = sys.argv[1], sys.argv[2], sys.argv[3]
SENSITIVE = ("token", "secret", "password", "apikey", "api_key", "immichkey", "webhook")

def sanitize(obj):
    if isinstance(obj, dict):
        return {
            k: ("" if any(s in k.lower() for s in SENSITIVE) and isinstance(v, str) else sanitize(v))
            for k, v in obj.items()
        }
    if isinstance(obj, list):
        return [sanitize(i) for i in obj]
    if isinstance(obj, str):
        return obj.replace(home_dir, "__HOME__")
    return obj

with open(src) as f:
    data = json.load(f)
with open(dst, "w") as f:
    json.dump(sanitize(data), f, indent=2, ensure_ascii=False)
    f.write("\n")
PYEOF
}

main() {
  log_section "Sincronizando estado actual del sistema hacia DotFile"
  sync_dotfiles
  sync_wallpapers
  sync_gnome_extensions
  sync_gnome_dconf
  sync_vscode
  sync_flatpak_apps
  sync_phonebox
  log_success "Sincronización completa. Revisa 'git status' y 'git diff' antes de hacer commit."
}

main "$@"
