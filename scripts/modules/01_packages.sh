#!/usr/bin/env bash
# ==============================================================================
# Módulo 01: Repositorios de terceros y paquetes DNF.
# ==============================================================================

set -euo pipefail

install_dnf_packages_from_manifest() {
  local manifest_file="$1"
  local -a packages=()

  mapfile -t packages < <(read_non_comment_lines "$manifest_file")

  if [[ "${#packages[@]}" -eq 0 ]]; then
    log_warn "No hay paquetes DNF definidos en $manifest_file"
    return 0
  fi

  log_info "Instalando ${#packages[@]} paquetes DNF..."
  run_command_or_simulate sudo dnf install -y --skip-unavailable "${packages[@]}"
}

run_module_packages() {
  log_section "Módulo 01: Paquetes DNF y repositorios"

  if ! is_command_available dnf; then
    log_error "No se encontró 'dnf'. Este módulo está diseñado para Fedora."
    return 1
  fi

  # shellcheck source=../../packages/dnf-repos.sh
  source "$REPO_ROOT/packages/dnf-repos.sh"

  configure_third_party_dnf_repos
  install_dnf_packages_from_manifest "$REPO_ROOT/packages/dnf-packages.txt"
  log_success "Paquetes DNF procesados correctamente."
}
