#!/usr/bin/env bash
# ==============================================================================
# Módulo 07: PhoneBoxAgent (binario oficial, config sanitizada, iconos y systemd).
# Nota: No almacena certificados TLS (lan-cert.pfx) ni tokens privados; PhoneBox
# los regenera automáticamente al iniciar.
# ==============================================================================

set -euo pipefail

get_phonebox_linux_arch() {
  case "$(uname -m)" in
    x86_64|amd64) echo "x64" ;;
    aarch64|arm64) echo "arm64" ;;
    *) echo "x64" ;;
  esac
}

get_phonebox_latest_download_url() {
  local arch="$1"
  curl -fsSL "https://api.github.com/repos/ersinkoc/phonebox/releases/latest" \
    | python3 -c "
import json, sys
arch = sys.argv[1]
release = json.load(sys.stdin)
for asset in release.get('assets', []):
    name = asset.get('name', '')
    if name.startswith('PhoneBoxAgent-') and name.endswith(f'-linux-{arch}.zip'):
        print(asset['browser_download_url'])
        break
" "$arch"
}

install_phonebox_agent_if_missing() {
  local app_dir="$HOME/.local/share/PhoneBox/app"
  local agent_bin="$app_dir/PhoneBoxAgent"

  if [[ -x "$agent_bin" ]]; then
    log_info "PhoneBoxAgent ya está instalado en $agent_bin"
    return 0
  fi

  local arch
  arch="$(get_phonebox_linux_arch)"

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Descargaría e instalaría PhoneBoxAgent (linux-${arch}) en $app_dir"
    return 0
  fi

  log_info "Obteniendo último release de PhoneBoxAgent (linux-${arch})..."
  local download_url
  download_url="$(get_phonebox_latest_download_url "$arch")"

  if [[ -z "$download_url" ]]; then
    log_warn "No se encontró el asset linux-${arch} de PhoneBoxAgent en GitHub Releases."
    return 1
  fi

  local temp_zip
  temp_zip="$(mktemp --suffix=.zip)"
  mkdir -p "$app_dir"

  curl -fsSL "$download_url" -o "$temp_zip"
  unzip -qo "$temp_zip" -d "$app_dir"
  chmod +x "$agent_bin"
  rm -f "$temp_zip"
  log_success "PhoneBoxAgent instalado en $app_dir"
}

apply_phonebox_config_and_icons() {
  local source_dir="$REPO_ROOT/phonebox"
  local target_dir="$HOME/.config/PhoneBox"

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Copiaría configuración e iconos de PhoneBox en $target_dir"
    return 0
  fi

  mkdir -p "$target_dir/icons"

  if [[ -d "$source_dir/icons" ]]; then
    cp -u "$source_dir/icons"/* "$target_dir/icons"/ 2>/dev/null || true
  fi

  if [[ -f "$source_dir/config.json" ]]; then
    if [[ -f "$target_dir/config.json" ]]; then
      backup_existing_path "$target_dir/config.json"
    fi
    sed "s|__HOME__|${HOME}|g" "$source_dir/config.json" > "$target_dir/config.json"
    chmod 600 "$target_dir/config.json"
    log_success "Configuración de PhoneBox aplicada en $target_dir/config.json"
  fi
}

install_phonebox_systemd_service() {
  local source_unit="$REPO_ROOT/phonebox/phonebox.service"
  local target_dir="$HOME/.config/systemd/user"
  local target_unit="$target_dir/phonebox.service"

  if [[ ! -f "$source_unit" ]]; then
    return 0
  fi

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Instalaría y habilitaría $target_unit"
    return 0
  fi

  mkdir -p "$target_dir"
  cp "$source_unit" "$target_unit"

  if is_command_available systemctl; then
    systemctl --user daemon-reload || true
    systemctl --user enable --now phonebox.service \
      && log_success "Servicio systemd phonebox.service habilitado." \
      || log_warn "Servicio phonebox.service copiado; habilítalo al iniciar sesión gráfica."
  fi
}

run_module_phonebox() {
  log_section "Módulo 07: PhoneBox"

  install_phonebox_agent_if_missing
  apply_phonebox_config_and_icons
  install_phonebox_systemd_service
  log_success "PhoneBox configurado correctamente (recuerda emparejar tu Android una vez)."
}
