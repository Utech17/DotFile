#!/usr/bin/env bash
# ==============================================================================
# Configuración idempotente de repositorios DNF de terceros para Fedora.
# ==============================================================================

set -euo pipefail

write_repo_file_if_missing() {
  local repo_file="$1"
  local repo_content="$2"

  if [[ -f "$repo_file" ]]; then
    log_info "Repositorio ya presente: $repo_file"
    return 0
  fi

  if is_dry_run_enabled; then
    log_info "[DRY-RUN] Crearía repositorio: $repo_file"
    return 0
  fi

  printf "%s\n" "$repo_content" | sudo tee "$repo_file" >/dev/null
  log_success "Repositorio configurado: $repo_file"
}

enable_rpmfusion_repositories() {
  local fedora_ver
  fedora_ver="$(get_fedora_version)"

  if rpm -q rpmfusion-free-release rpmfusion-nonfree-release >/dev/null 2>&1; then
    log_info "RPM Fusion ya está habilitado."
    return 0
  fi

  run_command_or_simulate sudo dnf install -y \
    "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${fedora_ver}.noarch.rpm" \
    "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-${fedora_ver}.noarch.rpm"
}

enable_copr_lazygit() {
  if [[ -f /etc/yum.repos.d/_copr:copr.fedorainfracloud.org:atim:lazygit.repo ]]; then
    log_info "COPR atim/lazygit ya está habilitado."
    return 0
  fi

  run_command_or_simulate sudo dnf copr enable -y atim/lazygit
}

configure_third_party_dnf_repos() {
  log_section "Configurando repositorios DNF de terceros"

  enable_rpmfusion_repositories
  enable_copr_lazygit

  write_repo_file_if_missing "/etc/yum.repos.d/vscode.repo" "[code]
name=Visual Studio Code
baseurl=https://packages.microsoft.com/yumrepos/vscode
enabled=1
autorefresh=1
type=rpm-md
gpgcheck=1
gpgkey=https://packages.microsoft.com/keys/microsoft.asc"

  write_repo_file_if_missing "/etc/yum.repos.d/brave-browser.repo" "[brave-browser]
name=Brave Browser
enabled=1
gpgcheck=1
gpgkey=https://brave-browser-rpm-release.s3.brave.com/brave-core.asc
baseurl=https://brave-browser-rpm-release.s3.brave.com/\$basearch"

  write_repo_file_if_missing "/etc/yum.repos.d/google-chrome.repo" "[google-chrome]
name=google-chrome
baseurl=https://dl.google.com/linux/chrome/rpm/stable/x86_64
enabled=1
gpgcheck=1
gpgkey=https://dl.google.com/linux/linux_signing_key.pub"

  write_repo_file_if_missing "/etc/yum.repos.d/antigravity.repo" "[antigravity-rpm]
name=Antigravity RPM Repository
baseurl=https://us-central1-yum.pkg.dev/projects/antigravity-auto-updater-dev/antigravity-rpm
enabled=1
gpgcheck=0"

  write_repo_file_if_missing "/etc/yum.repos.d/docker-ce.repo" "[docker-ce-stable]
name=Docker CE Stable - \$basearch
baseurl=https://download.docker.com/linux/fedora/\$releasever/\$basearch/stable
enabled=1
gpgcheck=1
gpgkey=https://download.docker.com/linux/fedora/gpg"

  write_repo_file_if_missing "/etc/yum.repos.d/adoptium-temurin-java-repository.repo" "[adoptium-temurin-java-repository]
name=Adoptium
baseurl=https://packages.adoptium.net/artifactory/rpm/fedora/\$releasever/\$basearch
enabled=1
gpgcheck=1
gpgkey=https://packages.adoptium.net/artifactory/api/gpg/key/public
enabled_metadata=1"
}
