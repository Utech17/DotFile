#!/usr/bin/env bash
# ==============================================================================
# Orquestador principal de DotFile para Fedora Workstation (GNOME + Zsh).
# Uso: ./install.sh [--all | --packages --flatpak --dotfiles --gnome --vscode] [--dry-run]
# ==============================================================================

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export REPO_ROOT
export BACKUP_DIR="$HOME/.dotfiles-backup-$(date +%Y%m%d-%H%M%S)"
export DRY_RUN="false"

# shellcheck source=scripts/lib/common.sh
source "$REPO_ROOT/scripts/lib/common.sh"

declare -a SELECTED_MODULES=()

print_usage() {
  cat <<'EOF'
Uso: ./install.sh [OPCIONES]

Sin opciones ejecuta --all (instalación completa).

Opciones:
  --all          Ejecuta todos los módulos base en orden (sin gaming)
  --packages     Configura repositorios DNF de terceros e instala paquetes
  --flatpak      Configura Flathub e instala aplicaciones Flatpak
  --dotfiles     Instala Oh-My-Zsh, enlaza dotfiles y configura Zsh
  --gnome        Copia fondos, instala extensiones GNOME y carga dconf
  --vscode       Aplica settings.json e instala extensiones de VS Code
  --phonebox          Instala PhoneBoxAgent, config sanitizada, iconos y servicio systemd
  --cleanyourtv       Clona CleanYourTV, crea venv Python e instala scripts Sansui (tv-sala)
  --antigravity-sync  Instala antigravity-sync (Git privado + Google Drive rclone + systemd)
  --gaming            (Opcional) Instala juegos y utilidades gaming (Steam, MangoHud, Heroic, etc.)
  --dry-run           Simula todas las acciones sin modificar el sistema
  -h, --help          Muestra esta ayuda
EOF
}

register_all_modules() {
  SELECTED_MODULES=("01_packages" "02_flatpak" "03_dotfiles" "04_gnome" "05_vscode" "07_phonebox" "08_cleanyourtv" "09_antigravity_sync")
}

parse_arguments() {
  if [[ "$#" -eq 0 ]]; then
    register_all_modules
    return 0
  fi

  while [[ "$#" -gt 0 ]]; do
    case "$1" in
      --all)              register_all_modules ;;
      --packages)         SELECTED_MODULES+=("01_packages") ;;
      --flatpak)          SELECTED_MODULES+=("02_flatpak") ;;
      --dotfiles)         SELECTED_MODULES+=("03_dotfiles") ;;
      --gnome)            SELECTED_MODULES+=("04_gnome") ;;
      --vscode)           SELECTED_MODULES+=("05_vscode") ;;
      --gaming)           SELECTED_MODULES+=("06_gaming") ;;
      --phonebox)         SELECTED_MODULES+=("07_phonebox") ;;
      --cleanyourtv)      SELECTED_MODULES+=("08_cleanyourtv") ;;
      --antigravity-sync) SELECTED_MODULES+=("09_antigravity_sync") ;;
      --dry-run)          DRY_RUN="true" ;;
      -h|--help)          print_usage; exit 0 ;;
      *)
        log_error "Opción desconocida: $1"
        print_usage
        exit 1
        ;;
    esac
    shift
  done

  if [[ "${#SELECTED_MODULES[@]}" -eq 0 ]]; then
    register_all_modules
  fi
}

execute_module_by_id() {
  local module_id="$1"
  local module_file="$REPO_ROOT/scripts/modules/${module_id}.sh"
  local module_fn="run_module_${module_id#*_}"

  # shellcheck disable=SC1090
  source "$module_file"
  "$module_fn"
}

main() {
  parse_arguments "$@"

  log_section "Iniciando instalación de DotFile"
  if is_dry_run_enabled; then
    log_warn "Modo simulación (--dry-run) activo: no se realizarán cambios."
  fi

  local module_id
  for module_id in "${SELECTED_MODULES[@]}"; do
    execute_module_by_id "$module_id"
  done

  log_section "Instalación finalizada"
  log_success "Reinicia tu sesión de GNOME para activar por completo extensiones y shell."
}

main "$@"
