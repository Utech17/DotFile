#!/usr/bin/env bash
# ==============================================================================
# Módulo 06 (opcional): Juegos, launchers y utilidades gaming (--gaming).
# ==============================================================================

set -euo pipefail

install_gaming_dnf_packages() {
  local manifest_file="$REPO_ROOT/packages/gaming-dnf.txt"
  local -a packages=()

  mapfile -t packages < <(read_non_comment_lines "$manifest_file")

  if [[ "${#packages[@]}" -eq 0 ]]; then
    return 0
  fi

  log_info "Instalando ${#packages[@]} paquetes gaming DNF..."
  run_command_or_simulate sudo dnf install -y --skip-unavailable "${packages[@]}"
}

install_gaming_flatpak_apps() {
  local manifest_file="$REPO_ROOT/packages/gaming-flatpak.txt"
  local -a apps=()

  mapfile -t apps < <(read_non_comment_lines "$manifest_file")

  if [[ "${#apps[@]}" -eq 0 ]]; then
    return 0
  fi

  if ! is_command_available flatpak; then
    run_command_or_simulate sudo dnf install -y flatpak
  fi

  if ! flatpak remotes --columns=name 2>/dev/null | grep -qx 'flathub'; then
    run_command_or_simulate flatpak remote-add --if-not-exists flathub \
      https://dl.flathub.org/repo/flathub.flatpakrepo
  fi

  log_info "Instalando ${#apps[@]} aplicaciones gaming Flatpak..."
  run_command_or_simulate flatpak install -y --noninteractive flathub "${apps[@]}"
}

run_module_gaming() {
  log_section "Módulo 06 (Opcional): Gaming"

  install_gaming_dnf_packages
  install_gaming_flatpak_apps
  log_success "Módulo de gaming procesado correctamente."
}
