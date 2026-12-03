#!/usr/bin/env bash
# ==============================================================================
# Utilidades compartidas para los módulos de instalación y sincronización.
# Principios: Responsabilidad única y separación entre consultas y comandos.
# ==============================================================================

set -euo pipefail

# --- Colores de salida ---
readonly COLOR_RESET='\033[0m'
readonly COLOR_BLUE='\033[1;34m'
readonly COLOR_GREEN='\033[1;32m'
readonly COLOR_YELLOW='\033[1;33m'
readonly COLOR_RED='\033[1;31m'

# --- Consultas (Queries: sin efectos secundarios) ---

is_command_available() {
  local command_name="$1"
  command -v "$command_name" >/dev/null 2>&1
}

is_dry_run_enabled() {
  [[ "${DRY_RUN:-false}" == "true" ]]
}

get_fedora_version() {
  rpm -E '%fedora'
}

read_non_comment_lines() {
  local file_path="$1"
  grep -Ev '^\s*(#|$)' "$file_path" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'
}

# --- Comandos de registro (Logging) ---

log_section() {
  local title="$1"
  printf "\n${COLOR_BLUE}==> %s${COLOR_RESET}\n" "$title"
}

log_info() {
  printf "${COLOR_BLUE}[INFO]${COLOR_RESET} %s\n" "$1"
}

log_success() {
  printf "${COLOR_GREEN}[OK]${COLOR_RESET} %s\n" "$1"
}

log_warn() {
  printf "${COLOR_YELLOW}[WARN]${COLOR_RESET} %s\n" "$1"
}

log_error() {
  printf "${COLOR_RED}[ERROR]${COLOR_RESET} %s\n" "$1" >&2
}

# --- Comandos de ejecución y archivos ---

run_command_or_simulate() {
  if is_dry_run_enabled; then
    log_info "[DRY-RUN] $*"
    return 0
  fi
  "$@"
}

backup_existing_path() {
  local target_path="$1"
  local backup_root="${BACKUP_DIR:-$HOME/.dotfiles-backup-$(date +%Y%m%d-%H%M%S)}"

  if [[ ! -e "$target_path" && ! -L "$target_path" ]]; then
    return 0
  fi

  local relative_path="${target_path#"$HOME"/}"
  local destination_path="$backup_root/$relative_path"

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Respaldaría $target_path -> $destination_path"
    return 0
  fi

  mkdir -p "$(dirname "$destination_path")"
  mv "$target_path" "$destination_path"
  log_info "Respaldo creado: $destination_path"
}

create_managed_symlink() {
  local source_path="$1"
  local target_path="$2"

  if [[ -L "$target_path" && "$(readlink -f "$target_path")" == "$(readlink -f "$source_path")" ]]; then
    log_info "Enlace ya configurado: $target_path"
    return 0
  fi

  backup_existing_path "$target_path"

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Enlazaría $target_path -> $source_path"
    return 0
  fi

  mkdir -p "$(dirname "$target_path")"
  ln -s "$source_path" "$target_path"
  log_success "Enlazado: $target_path -> $source_path"
}
