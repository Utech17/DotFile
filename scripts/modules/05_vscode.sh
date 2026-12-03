#!/usr/bin/env bash
# ==============================================================================
# Módulo 05: Configuración y extensiones de Visual Studio Code.
# ==============================================================================

set -euo pipefail

apply_vscode_settings() {
  local source_settings="$REPO_ROOT/vscode/settings.json"
  local target_dir="$HOME/.config/Code/User"
  local target_settings="$target_dir/settings.json"

  if [[ ! -f "$source_settings" ]]; then
    log_warn "No se encontró $source_settings"
    return 0
  fi

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Aplicaría settings.json en $target_settings"
    return 0
  fi

  mkdir -p "$target_dir"
  backup_existing_path "$target_settings"
  sed "s|/home/utech17|${HOME}|g" "$source_settings" > "$target_settings"
  log_success "Configuración de VS Code aplicada en $target_settings"
}

install_vscode_extensions_from_manifest() {
  local manifest_file="$1"

  if ! is_command_available code; then
    log_warn "No se encontró el comando 'code'; omitiendo instalación de extensiones."
    return 0
  fi

  local -a extensions=()
  mapfile -t extensions < <(read_non_comment_lines "$manifest_file")

  if [[ "${#extensions[@]}" -eq 0 ]]; then
    log_warn "No hay extensiones de VS Code en $manifest_file"
    return 0
  fi

  log_info "Instalando ${#extensions[@]} extensiones de VS Code..."
  local extension_id
  for extension_id in "${extensions[@]}"; do
    run_command_or_simulate code --install-extension "$extension_id" --force \
      || log_warn "No se pudo instalar extensión de VS Code: $extension_id"
  done
}

run_module_vscode() {
  log_section "Módulo 05: Visual Studio Code"

  apply_vscode_settings
  install_vscode_extensions_from_manifest "$REPO_ROOT/vscode/extensions.txt"
  log_success "VS Code configurado correctamente."
}
