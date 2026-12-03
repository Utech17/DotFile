#!/usr/bin/env bash
# ==============================================================================
# Módulo 04: Fondos de pantalla, extensiones de GNOME Shell y ajustes dconf.
# ==============================================================================

set -euo pipefail

get_gnome_shell_major_version() {
  gnome-shell --version 2>/dev/null | awk '{print $3}' | cut -d. -f1
}

is_gnome_extension_installed() {
  local uuid="$1"
  gnome-extensions info "$uuid" >/dev/null 2>&1
}

install_wallpapers() {
  local source_dir="$REPO_ROOT/gnome/wallpapers"
  local target_dir="$HOME/.local/share/backgrounds"

  if [[ ! -d "$source_dir" ]]; then
    log_warn "No existe carpeta de fondos: $source_dir"
    return 0
  fi

  log_info "Copiando fondos de pantalla a $target_dir..."
  run_command_or_simulate mkdir -p "$target_dir"
  run_command_or_simulate cp -u "$source_dir"/* "$target_dir"/
  log_success "Fondos de pantalla sincronizados."
}

download_and_install_gnome_extension() {
  local uuid="$1"
  local shell_version="$2"

  if is_gnome_extension_installed "$uuid"; then
    log_info "Extensión GNOME ya instalada: $uuid"
    return 0
  fi

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Descargaría e instalaría extensión GNOME: $uuid"
    return 0
  fi

  local api_url="https://extensions.gnome.org/extension-info/?uuid=${uuid}&shell_version=${shell_version}"
  local download_path
  download_path="$(curl -fsSL "$api_url" 2>/dev/null | python3 -c 'import sys, json; data = json.load(sys.stdin); print(data.get("download_url", ""))' 2>/dev/null || true)"

  if [[ -z "$download_path" ]]; then
    log_warn "No se pudo obtener descarga automática para '$uuid' (GNOME $shell_version). Instálala desde Extension Manager."
    return 0
  fi

  local temp_zip
  temp_zip="$(mktemp --suffix=.zip)"

  if curl -fsSL "https://extensions.gnome.org${download_path}" -o "$temp_zip"; then
    gnome-extensions install --force "$temp_zip" >/dev/null 2>&1 \
      && log_success "Extensión GNOME instalada: $uuid" \
      || log_warn "No se pudo instalar extensión GNOME: $uuid"
  else
    log_warn "Error descargando extensión GNOME: $uuid"
  fi

  rm -f "$temp_zip"
}

enable_gnome_extension() {
  local uuid="$1"

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Habilitaría extensión GNOME: $uuid"
    return 0
  fi

  gnome-extensions enable "$uuid" >/dev/null 2>&1 \
    && log_info "Extensión habilitada: $uuid" \
    || log_warn "Extensión '$uuid' quedará pendiente hasta reiniciar sesión de GNOME."
}

install_gnome_extensions_from_manifest() {
  local manifest_file="$1"

  if ! is_command_available gnome-extensions || ! is_command_available gnome-shell; then
    log_warn "GNOME Shell no detectado; omitiendo instalación de extensiones."
    return 0
  fi

  local shell_version
  shell_version="$(get_gnome_shell_major_version)"
  log_info "Detectado GNOME Shell versión $shell_version"

  local -a extensions=()
  mapfile -t extensions < <(read_non_comment_lines "$manifest_file")

  local uuid
  for uuid in "${extensions[@]}"; do
    download_and_install_gnome_extension "$uuid" "$shell_version"
    enable_gnome_extension "$uuid"
  done
}

apply_dconf_preferences() {
  local dconf_file="$REPO_ROOT/gnome/dconf-settings.ini"

  if ! is_command_available dconf; then
    log_warn "No se encontró 'dconf'; omitiendo carga de preferencias de GNOME."
    return 0
  fi

  if [[ ! -f "$dconf_file" ]]; then
    log_warn "No existe archivo dconf: $dconf_file"
    return 0
  fi

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Aplicaría ajustes dconf desde $dconf_file"
    return 0
  fi

  log_info "Aplicando preferencias de GNOME desde dconf..."
  sed "s|__HOME__|${HOME}|g" "$dconf_file" | dconf load /
  log_success "Preferencias dconf aplicadas."
}

run_module_gnome() {
  log_section "Módulo 04: GNOME (fondos, extensiones y preferencias)"

  install_wallpapers
  install_gnome_extensions_from_manifest "$REPO_ROOT/gnome/extensions.txt"
  apply_dconf_preferences
  log_success "Entorno GNOME configurado correctamente."
}
