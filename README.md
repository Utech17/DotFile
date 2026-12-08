# DotFile — Fedora Workstation (GNOME + Zsh)

Instalador automatizado e idempotente para restaurar en un solo comando todo tu entorno de Fedora: repositorios, apps DNF y Flatpak, dotfiles (Zsh, Oh-My-Zsh, Kitty, Fastfetch, Lazygit, Git), ajustes de GNOME (`dconf`), extensiones de GNOME Shell, fondos de pantalla y configuración/extensiones de VS Code.

## Instalación en un solo comando

En una instalación limpia de Fedora:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Utech17/DotFile/main/bootstrap.sh)
```

## Uso local y por módulos

Si ya clonaste el repositorio en `~/DotFile`:

```bash
cd ~/DotFile

# Instalación base completa (sin juegos)
./install.sh --all

# Instalación completa + juegos (Steam, MangoHud, Heroic, Minecraft, Sober)
./install.sh --all --gaming

# Simular sin hacer cambios (dry-run)
./install.sh --all --dry-run

# Instalar solo módulos específicos
./install.sh --dotfiles --gnome
./install.sh --packages --flatpak
./install.sh --vscode
./install.sh --phonebox --cleanyourtv
./install.sh --antigravity-sync
./install.sh --gaming
```

## Sincronización automática de Antigravity (casa ↔ trabajo)

Tras instalar con `--antigravity-sync`, ejecuta **una sola vez** en cada PC Linux:

```bash
antigravity-sync setup <URL_DE_TU_REPO_PRIVADO_GIT>
```

Esto conecta tu repo Git privado (para reglas, agentes, plugins, MCP y `settings.json`) y autoriza Google Drive vía `rclone` (para `conversations/`, `brain/`, `knowledge/` y snapshot seguro de `conversation_summaries.db`), activando `systemd --user` al iniciar sesión, cada 15 minutos y al cerrar sesión.

## Actualizar el repositorio con tus cambios actuales

Cuando cambies fondos, instales una extensión nueva o modifiques tus ajustes de GNOME/VS Code/Zsh, ejecuta:

```bash
cd ~/DotFile
./sync.sh
git status
git add -A && git commit -m "chore: sync system configs" && git push
```

## Estructura del repositorio

```text
DotFile/
├── bootstrap.sh            # Entrada remota de un solo comando
├── install.sh              # Orquestador principal por módulos
├── sync.sh                 # Exporta tus ajustes actuales al repo
├── dotfiles/               # .zshrc, .zshenv, .gitconfig y .config/{fastfetch,kitty,lazygit,zsh}
├── gnome/
│   ├── dconf-settings.ini  # Preferencias de GNOME y sus extensiones (rutas portables)
│   ├── extensions.txt      # UUIDs de extensiones activas de GNOME Shell
│   └── wallpapers/         # Fondos de pantalla
├── vscode/
│   ├── settings.json       # Configuración de usuario de VS Code
│   └── extensions.txt      # Lista de extensiones de VS Code
├── packages/
│   ├── dnf-repos.sh        # RPM Fusion, Brave, Chrome, VS Code, Antigravity, Docker, Adoptium, COPR
│   ├── dnf-packages.txt    # Paquetes DNF seleccionados
│   └── flatpak-apps.txt    # Aplicaciones Flatpak (Flathub)
└── scripts/
    ├── lib/common.sh       # Utilidades compartidas (logging, backups, symlinks)
    └── modules/            # Módulos desacoplados 01..05
```
