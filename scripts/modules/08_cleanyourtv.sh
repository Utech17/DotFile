#!/usr/bin/env bash
# ==============================================================================
# Módulo 08: CleanYourTV (repo oficial, venv Python y scripts Sansui).
# Nota: No ejecuta cambios sobre la TV automáticamente ni incluye backups privados
# ni claves ADB (adbkey).
# ==============================================================================

set -euo pipefail

readonly CLEANYOURTV_REPO_URL="https://github.com/Gathin23/cleanyourtv.git"
readonly CLEANYOURTV_INSTALL_DIR="${CLEANYOURTV_DIR:-$HOME/.local/share/cleanyourtv}"

clone_or_update_cleanyourtv() {
  if [[ -d "$CLEANYOURTV_INSTALL_DIR/.git" ]]; then
    log_info "Actualizando CleanYourTV en $CLEANYOURTV_INSTALL_DIR..."
    run_command_or_simulate git -C "$CLEANYOURTV_INSTALL_DIR" pull --ff-only
    return 0
  fi

  log_info "Clonando CleanYourTV en $CLEANYOURTV_INSTALL_DIR..."
  run_command_or_simulate mkdir -p "$(dirname "$CLEANYOURTV_INSTALL_DIR")"
  run_command_or_simulate git clone "$CLEANYOURTV_REPO_URL" "$CLEANYOURTV_INSTALL_DIR"
}

setup_cleanyourtv_python_venv() {
  local tools_dir="$CLEANYOURTV_INSTALL_DIR/tools"
  local venv_dir="$tools_dir/venv"
  local requirements_file="$tools_dir/requirements.txt"

  if ! is_command_available python3; then
    log_warn "python3 no encontrado; omitiendo entorno virtual de CleanYourTV."
    return 0
  fi

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Crearía venv Python e instalaría $requirements_file"
    return 0
  fi

  if [[ ! -d "$venv_dir" ]]; then
    log_info "Creando entorno virtual Python en $venv_dir..."
    python3 -m venv "$venv_dir"
  fi

  if [[ -f "$requirements_file" ]]; then
    log_info "Instalando dependencias Python de CleanYourTV..."
    "$venv_dir/bin/pip" install --quiet -r "$requirements_file"
  fi
}

install_cleanyourtv_custom_scripts() {
  local source_dir="$REPO_ROOT/cleanyourtv"

  if [[ ! -d "$source_dir" ]]; then
    return 0
  fi

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Copiaría scripts Sansui y enlazaría ~/.local/bin/tv-sala"
    return 0
  fi

  cp "$source_dir/debloat_sansui.txt" "$CLEANYOURTV_INSTALL_DIR/debloat_sansui.txt"
  cp "$source_dir/restore_sansui.sh" "$CLEANYOURTV_INSTALL_DIR/restore_sansui.sh"
  cp "$source_dir/tv-sala.sh" "$CLEANYOURTV_INSTALL_DIR/tools/tv-sala.sh"
  chmod +x "$CLEANYOURTV_INSTALL_DIR/restore_sansui.sh" "$CLEANYOURTV_INSTALL_DIR/tools/tv-sala.sh"

  mkdir -p "$HOME/.local/bin"
  ln -sf "$CLEANYOURTV_INSTALL_DIR/tools/tv-sala.sh" "$HOME/.local/bin/tv-sala"
  log_success "Scripts Sansui instalados y comando 'tv-sala' disponible en ~/.local/bin/tv-sala"
}

run_module_cleanyourtv() {
  log_section "Módulo 08: CleanYourTV"

  clone_or_update_cleanyourtv
  setup_cleanyourtv_python_venv
  install_cleanyourtv_custom_scripts
  log_success "CleanYourTV configurado correctamente."
}
