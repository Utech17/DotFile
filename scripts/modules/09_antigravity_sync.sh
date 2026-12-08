#!/usr/bin/env bash
# ==============================================================================
# Módulo 09: Sincronización automática híbrida para Antigravity
# (Repo Git privado para configs + Google Drive vía rclone para chats/brain).
# ==============================================================================

set -euo pipefail

install_rclone_if_missing() {
  if is_command_available rclone; then
    log_info "rclone ya está instalado."
    return 0
  fi

  log_info "Instalando rclone vía DNF..."
  run_command_or_simulate sudo dnf install -y rclone
}

install_antigravity_sync_binary() {
  local source_script="$REPO_ROOT/antigravity-sync/antigravity-sync.sh"
  local target_bin="$HOME/.local/bin/antigravity-sync"

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Instalaría $target_bin"
    return 0
  fi

  mkdir -p "$HOME/.local/bin"
  cp "$source_script" "$target_bin"
  chmod +x "$target_bin"
  log_success "Instalado: $target_bin"
}

install_antigravity_sync_systemd_units() {
  local source_dir="$REPO_ROOT/antigravity-sync/systemd"
  local target_dir="$HOME/.config/systemd/user"

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Instalaría unidades systemd en $target_dir"
    return 0
  fi

  mkdir -p "$target_dir"
  cp "$source_dir"/antigravity-sync*.service "$source_dir"/antigravity-sync.timer "$target_dir"/

  if is_command_available systemctl; then
    systemctl --user daemon-reload || true
  fi
  log_success "Unidades systemd --user de antigravity-sync instaladas."
}

enable_antigravity_sync_if_configured() {
  local config_file="${XDG_CONFIG_HOME:-$HOME/.config}/antigravity-sync.conf"

  if [[ ! -f "$config_file" ]]; then
    log_warn "Falta el enlace inicial (1 sola vez). Ejecuta:"
    log_warn "  antigravity-sync setup <URL_DE_TU_REPO_PRIVADO_GIT>"
    return 0
  fi

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Habilitaría antigravity-sync.timer y antigravity-sync-session.service"
    return 0
  fi

  if is_command_available systemctl; then
    systemctl --user enable --now antigravity-sync.timer antigravity-sync-session.service || true
    log_success "Servicios automáticos de antigravity-sync habilitados."
  fi
}

run_module_antigravity_sync() {
  log_section "Módulo 09: Antigravity Sync automático (Git privado + Google Drive)"

  install_rclone_if_missing
  install_antigravity_sync_binary
  install_antigravity_sync_systemd_units
  enable_antigravity_sync_if_configured
}
