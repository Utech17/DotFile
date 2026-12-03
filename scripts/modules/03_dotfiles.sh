#!/usr/bin/env bash
# ==============================================================================
# Módulo 03: Oh-My-Zsh, dotfiles (Zsh, Kitty, Fastfetch, Lazygit, Git) y shell.
# ==============================================================================

set -euo pipefail

install_oh_my_zsh_if_missing() {
  if [[ -d "$HOME/.oh-my-zsh" ]]; then
    log_info "Oh-My-Zsh ya está instalado."
    return 0
  fi

  log_info "Instalando Oh-My-Zsh en modo desatendido..."
  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Instalaría Oh-My-Zsh en $HOME/.oh-my-zsh"
    return 0
  fi

  RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c \
    "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
  log_success "Oh-My-Zsh instalado."
}

link_home_dotfiles() {
  local dotfiles_root="$REPO_ROOT/dotfiles"

  create_managed_symlink "$dotfiles_root/.zshrc" "$HOME/.zshrc"
  create_managed_symlink "$dotfiles_root/.zshenv" "$HOME/.zshenv"
  create_managed_symlink "$dotfiles_root/.gitconfig" "$HOME/.gitconfig"
}

link_xdg_config_directories() {
  local config_source_root="$REPO_ROOT/dotfiles/.config"
  local -a config_dirs=("fastfetch" "kitty" "lazygit" "zsh")
  local dir_name

  for dir_name in "${config_dirs[@]}"; do
    if [[ -d "$config_source_root/$dir_name" ]]; then
      create_managed_symlink "$config_source_root/$dir_name" "$HOME/.config/$dir_name"
    fi
  done
}

set_zsh_as_default_shell() {
  if ! is_command_available zsh; then
    log_warn "Zsh no está instalado; omitiendo cambio de shell por defecto."
    return 0
  fi

  local zsh_path
  zsh_path="$(command -v zsh)"

  if [[ "${SHELL:-}" == "$zsh_path" ]]; then
    log_info "Zsh ya es el shell por defecto."
    return 0
  fi

  log_info "Configurando Zsh como shell por defecto..."
  run_command_or_simulate sudo chsh -s "$zsh_path" "$USER"
  log_success "Shell por defecto cambiado a $zsh_path"
}

run_module_dotfiles() {
  log_section "Módulo 03: Dotfiles y entorno Zsh"

  install_oh_my_zsh_if_missing
  link_home_dotfiles
  link_xdg_config_directories
  set_zsh_as_default_shell
  log_success "Dotfiles aplicados correctamente."
}
