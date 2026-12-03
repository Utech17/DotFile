#!/usr/bin/env bash
# ==============================================================================
# Módulo 02: Flathub y aplicaciones Flatpak.
# ==============================================================================

set -euo pipefail

ensure_flathub_remote() {
  if flatpak remotes --columns=name 2>/dev/null | grep -qx 'flathub'; then
    log_info "Remoto Flathub ya configurado."
    return 0
  fi

  log_info "Agregando remoto Flathub..."
  run_command_or_simulate flatpak remote-add --if-not-exists flathub \
    https://dl.flathub.org/repo/flathub.flatpakrepo
}

install_flatpak_apps_from_manifest() {
  local manifest_file="$1"
  local -a apps=()

  mapfile -t apps < <(read_non_comment_lines "$manifest_file")

  if [[ "${#apps[@]}" -eq 0 ]]; then
    log_warn "No hay aplicaciones Flatpak definidas en $manifest_file"
    return 0
  fi

  log_info "Instalando ${#apps[@]} aplicaciones Flatpak..."
  run_command_or_simulate flatpak install -y --noninteractive flathub "${apps[@]}"
}

run_module_flatpak() {
  log_section "Módulo 02: Aplicaciones Flatpak"

  if ! is_command_available flatpak; then
    log_warn "Flatpak no está instalado. Instalando flatpak vía DNF..."
    run_command_or_simulate sudo dnf install -y flatpak
  fi

  ensure_flathub_remote
  install_flatpak_apps_from_manifest "$REPO_ROOT/packages/flatpak-apps.txt"
  log_success "Aplicaciones Flatpak procesadas correctamente."
}
