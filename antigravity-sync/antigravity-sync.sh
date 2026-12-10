#!/usr/bin/env bash
# ==============================================================================
# antigravity-sync — Sincronización híbrida automática para Google Antigravity
#   - Configs (~1.3 MB): Repo Git privado
#   - Chats, brain, knowledge y SQLite DB (merge por conversation_id): Google Drive
# ==============================================================================

set -euo pipefail

readonly CONFIG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/antigravity-sync.conf"
readonly LOCK_FILE="${XDG_RUNTIME_DIR:-/tmp}/antigravity-sync.lock"

# Valores por defecto (se sobrescriben desde CONFIG_FILE)
ANTIGRAVITY_SYNC_REPO=""
ANTIGRAVITY_SYNC_GIT_DIR="$HOME/.local/share/antigravity-sync-git"
ANTIGRAVITY_SYNC_RCLONE_REMOTE="gdrive"
ANTIGRAVITY_SYNC_RCLONE_PATH="AntigravitySync"

# --- Consultas (Queries) ---

is_antigravity_running() {
  pgrep -f "/antigravity" >/dev/null 2>&1 || pgrep -x "antigravity" >/dev/null 2>&1
}

is_network_available() {
  curl -fsS --max-time 4 https://www.googleapis.com >/dev/null 2>&1 \
    || curl -fsS --max-time 4 https://github.com >/dev/null 2>&1
}

wait_for_network() {
  local max_attempts="${1:-12}"
  local attempt=1

  while [[ "$attempt" -le "$max_attempts" ]]; do
    if is_network_available; then
      return 0
    fi
    sleep 5
    attempt=$((attempt + 1))
  done
  return 1
}

is_configured() {
  [[ -f "$CONFIG_FILE" ]]
}

is_rclone_remote_configured() {
  local remote_name="$1"
  rclone listremotes 2>/dev/null | grep -qx "${remote_name}:"
}

# --- Registro (Logging) ---

log_info()  { printf "[%s] [INFO] %s\n" "$(date +%H:%M:%S)" "$1"; }
log_warn()  { printf "[%s] [WARN] %s\n" "$(date +%H:%M:%S)" "$1" >&2; }
log_error() { printf "[%s] [ERROR] %s\n" "$(date +%H:%M:%S)" "$1" >&2; }

load_configuration() {
  if ! is_configured; then
    log_error "No configurado. Ejecuta primero: antigravity-sync setup <URL_REPO_PRIVADO>"
    exit 1
  fi
  # shellcheck disable=SC1090
  source "$CONFIG_FILE"
}

acquire_exclusive_lock() {
  exec 9>"$LOCK_FILE"
  if ! flock -n 9; then
    log_warn "Ya hay una sincronización en curso; omitiendo."
    exit 0
  fi
}

# --- Operaciones Git (Configs ligeras) ---

ensure_git_repo_cloned() {
  if [[ -d "$ANTIGRAVITY_SYNC_GIT_DIR/.git" ]]; then
    return 0
  fi

  mkdir -p "$(dirname "$ANTIGRAVITY_SYNC_GIT_DIR")"
  git clone "$ANTIGRAVITY_SYNC_REPO" "$ANTIGRAVITY_SYNC_GIT_DIR"
}

export_configs_to_git_dir() {
  local dest="$ANTIGRAVITY_SYNC_GIT_DIR"
  mkdir -p "$dest/gemini" "$dest/antigravity" "$dest/ide"

  [[ -f "$HOME/.gemini/GEMINI.md" ]] && cp "$HOME/.gemini/GEMINI.md" "$dest/gemini/GEMINI.md"
  [[ -d "$HOME/.gemini/agents" ]] && rsync -a --delete "$HOME/.gemini/agents/" "$dest/gemini/agents/"
  [[ -d "$HOME/.gemini/config" ]] && rsync -a --delete "$HOME/.gemini/config/" "$dest/gemini/config/"
  [[ -f "$HOME/.gemini/antigravity/browserAllowlist.txt" ]] \
    && cp "$HOME/.gemini/antigravity/browserAllowlist.txt" "$dest/antigravity/browserAllowlist.txt"
  [[ -f "$HOME/.config/Antigravity/User/settings.json" ]] \
    && cp "$HOME/.config/Antigravity/User/settings.json" "$dest/ide/settings.json"
  [[ -d "$HOME/.config/Antigravity/User/snippets" ]] \
    && rsync -a --delete "$HOME/.config/Antigravity/User/snippets/" "$dest/ide/snippets/"
}

import_configs_from_git_dir() {
  local src="$ANTIGRAVITY_SYNC_GIT_DIR"
  mkdir -p "$HOME/.gemini/antigravity" "$HOME/.config/Antigravity/User"

  [[ -f "$src/gemini/GEMINI.md" ]] && cp "$src/gemini/GEMINI.md" "$HOME/.gemini/GEMINI.md"
  [[ -d "$src/gemini/agents" ]] && rsync -a "$src/gemini/agents/" "$HOME/.gemini/agents/"
  [[ -d "$src/gemini/config" ]] && rsync -a "$src/gemini/config/" "$HOME/.gemini/config/"
  [[ -f "$src/antigravity/browserAllowlist.txt" ]] \
    && cp "$src/antigravity/browserAllowlist.txt" "$HOME/.gemini/antigravity/browserAllowlist.txt"
  [[ -f "$src/ide/settings.json" ]] \
    && cp "$src/ide/settings.json" "$HOME/.config/Antigravity/User/settings.json"
  [[ -d "$src/ide/snippets" ]] \
    && rsync -a "$src/ide/snippets/" "$HOME/.config/Antigravity/User/snippets/"
}

pull_configs_from_git() {
  ensure_git_repo_cloned
  log_info "Descargando configuraciones desde Git privado..."
  git -C "$ANTIGRAVITY_SYNC_GIT_DIR" pull --rebase --autostash >/dev/null 2>&1 || true
  import_configs_from_git_dir
}

push_configs_to_git() {
  ensure_git_repo_cloned
  export_configs_to_git_dir

  git -C "$ANTIGRAVITY_SYNC_GIT_DIR" add -A
  if git -C "$ANTIGRAVITY_SYNC_GIT_DIR" diff --cached --quiet; then
    log_info "Sin cambios nuevos en configuraciones Git."
    return 0
  fi

  local commit_msg="sync($(hostname -s)): $(date '+%Y-%m-%d %H:%M')"
  git -C "$ANTIGRAVITY_SYNC_GIT_DIR" commit -m "$commit_msg" >/dev/null
  git -C "$ANTIGRAVITY_SYNC_GIT_DIR" pull --rebase -X ours >/dev/null 2>&1 || true
  git -C "$ANTIGRAVITY_SYNC_GIT_DIR" push >/dev/null
  log_info "Configuraciones subidas a Git privado."
}

# --- Operaciones SQLite seguras (snapshot y merge sin pérdida) ---

create_safe_sqlite_snapshot() {
  local source_db="$1"
  local snapshot_db="$2"

  if [[ ! -f "$source_db" ]]; then
    return 1
  fi

  python3 - "$source_db" "$snapshot_db" <<'PYEOF'
import sqlite3, sys
src_path, dst_path = sys.argv[1], sys.argv[2]
src = sqlite3.connect(f"file:{src_path}?mode=ro", uri=True)
dst = sqlite3.connect(dst_path)
with dst:
    src.backup(dst)
dst.close()
src.close()
PYEOF
}

merge_conversation_summaries_db() {
  local target_db="$1"
  local incoming_db="$2"
  local local_app_dir="$HOME/.gemini/antigravity"

  if [[ ! -f "$incoming_db" ]]; then
    return 0
  fi

  if [[ ! -f "$target_db" ]]; then
    cp "$incoming_db" "$target_db"
    return 0
  fi

  python3 - "$target_db" "$incoming_db" "$local_app_dir" <<'PYEOF'
import sqlite3, sys

target_path, incoming_path, app_dir = sys.argv[1], sys.argv[2], sys.argv[3]
conn = sqlite3.connect(target_path)
conn.execute("ATTACH DATABASE ? AS inc", (incoming_path,))

cols_info = conn.execute("PRAGMA main.table_info(conversation_summaries)").fetchall()
cols = [c[1] for c in cols_info]
col_list = ", ".join(f'"{c}"' for c in cols)

with conn:
    # Inserta chats nuevos que no existen en destino
    conn.execute(f"""
        INSERT OR IGNORE INTO main.conversation_summaries ({col_list})
        SELECT {col_list} FROM inc.conversation_summaries
    """)
    # Actualiza chats existentes solo si la copia entrante es más reciente
    conn.execute(f"""
        INSERT OR REPLACE INTO main.conversation_summaries ({col_list})
        SELECT {col_list}
        FROM inc.conversation_summaries AS i
        WHERE EXISTS (
            SELECT 1 FROM main.conversation_summaries AS m
            WHERE m.conversation_id = i.conversation_id
              AND i.last_modified_time > m.last_modified_time
        )
    """)
    conn.execute(
        "UPDATE main.conversation_summaries SET app_data_dir = ? WHERE app_data_dir != ''",
        (app_dir,),
    )

conn.execute("DETACH DATABASE inc")
conn.close()
PYEOF
}

# --- Operaciones Google Drive vía rclone (Chats, brain, knowledge, SQLite) ---

push_chats_to_gdrive() {
  local remote_base="${ANTIGRAVITY_SYNC_RCLONE_REMOTE}:${ANTIGRAVITY_SYNC_RCLONE_PATH}"
  local agy_dir="$HOME/.gemini/antigravity"

  log_info "Subiendo chats, brain y knowledge a Google Drive ($remote_base)..."

  local subdir
  for subdir in conversations brain knowledge annotations; do
    if [[ -d "$agy_dir/$subdir" ]]; then
      rclone copy "$agy_dir/$subdir" "$remote_base/$subdir" \
        --update \
        --fast-list \
        --exclude "*.db-wal" \
        --exclude "*.db-shm" \
        --exclude "**/scratch/**" \
        --exclude "**/cache/**" \
        --quiet
    fi
  done

  local temp_dir
  temp_dir="$(mktemp -d)"
  local local_snap="$temp_dir/local.db"
  local remote_snap="$temp_dir/remote.db"

  if create_safe_sqlite_snapshot "$agy_dir/conversation_summaries.db" "$local_snap"; then
    # Descarga primero el índice remoto y hace merge para nunca perder chats de otro equipo
    rclone copyto "$remote_base/conversation_summaries.db" "$remote_snap" --quiet 2>/dev/null || true
    if [[ -f "$remote_snap" ]]; then
      merge_conversation_summaries_db "$local_snap" "$remote_snap" || true
    fi
    rclone copyto "$local_snap" "$remote_base/conversation_summaries.db" --quiet
  fi

  rm -rf "$temp_dir"
  log_info "Chats y base de resúmenes respaldados en Google Drive."
}

pull_chats_from_gdrive() {
  local remote_base="${ANTIGRAVITY_SYNC_RCLONE_REMOTE}:${ANTIGRAVITY_SYNC_RCLONE_PATH}"
  local agy_dir="$HOME/.gemini/antigravity"
  mkdir -p "$agy_dir"

  if is_antigravity_running; then
    log_info "Antigravity está abierto; descargando solo chats nuevos sin tocar los abiertos..."
    local subdir
    for subdir in conversations brain knowledge annotations; do
      mkdir -p "$agy_dir/$subdir"
      rclone copy "$remote_base/$subdir" "$agy_dir/$subdir" \
        --ignore-existing \
        --fast-list \
        --exclude "*.db-wal" \
        --exclude "*.db-shm" \
        --quiet || true
    done
    return 0
  fi

  log_info "Descargando chats, brain y knowledge desde Google Drive ($remote_base)..."

  local subdir
  for subdir in conversations brain knowledge annotations; do
    mkdir -p "$agy_dir/$subdir"
    rclone copy "$remote_base/$subdir" "$agy_dir/$subdir" \
      --update \
      --fast-list \
      --exclude "*.db-wal" \
      --exclude "*.db-shm" \
      --quiet || true
  done

  local temp_dir
  temp_dir="$(mktemp -d)"
  local remote_snap="$temp_dir/remote.db"

  if rclone copyto "$remote_base/conversation_summaries.db" "$remote_snap" --quiet 2>/dev/null; then
    merge_conversation_summaries_db "$agy_dir/conversation_summaries.db" "$remote_snap" || true
    # Elimina caché proto para que Antigravity regenere el sidebar con todos los chats fusionados
    rm -f "$agy_dir/agyhub_summaries_proto.pb"
  fi
  rm -rf "$temp_dir"

  log_info "Descarga y fusión desde Google Drive completada."
}

# --- Comandos CLI ---

cmd_pull() {
  load_configuration
  acquire_exclusive_lock

  if ! wait_for_network 12; then
    log_warn "Sin conexión a internet tras esperar 60s; omitiendo pull."
    return 0
  fi

  pull_configs_from_git
  pull_chats_from_gdrive
}

cmd_push() {
  load_configuration
  acquire_exclusive_lock

  if ! is_network_available; then
    log_warn "Sin conexión a internet; omitiendo push."
    return 0
  fi

  push_configs_to_git
  push_chats_to_gdrive
}

cmd_auto() {
  load_configuration
  acquire_exclusive_lock

  if ! is_network_available; then
    log_warn "Sin conexión a internet; omitiendo ciclo automático."
    return 0
  fi

  pull_configs_from_git
  pull_chats_from_gdrive
  push_configs_to_git
  push_chats_to_gdrive
}

cmd_setup() {
  local repo_url="${1:-}"
  local remote_name="${2:-gdrive}"

  if [[ -z "$repo_url" ]]; then
    log_error "Uso: antigravity-sync setup <URL_REPO_PRIVADO_GIT> [NOMBRE_REMOTO_RCLONE]"
    exit 1
  fi

  mkdir -p "$(dirname "$CONFIG_FILE")"
  cat > "$CONFIG_FILE" <<EOF
ANTIGRAVITY_SYNC_REPO="$repo_url"
ANTIGRAVITY_SYNC_GIT_DIR="$HOME/.local/share/antigravity-sync-git"
ANTIGRAVITY_SYNC_RCLONE_REMOTE="$remote_name"
ANTIGRAVITY_SYNC_RCLONE_PATH="AntigravitySync"
EOF
  chmod 600 "$CONFIG_FILE"
  log_info "Configuración guardada en $CONFIG_FILE"

  if ! is_rclone_remote_configured "$remote_name"; then
    log_info "Configurando remoto de Google Drive '$remote_name' en rclone (se abrirá el navegador)..."
    rclone config create "$remote_name" drive
  else
    log_info "Remoto rclone '$remote_name:' ya existe."
  fi

  systemctl --user daemon-reload || true
  systemctl --user enable --now antigravity-sync.timer antigravity-sync-session.service || true

  log_info "Sincronizando con el repositorio y Google Drive..."
  cmd_pull
  cmd_push
  log_info "¡Listo! Sincronización automática activada (inicio de sesión, cada 15 min y cierre de sesión)."
}

cmd_status() {
  echo "Configuración: $CONFIG_FILE ($(is_configured && echo 'OK' || echo 'NO CONFIGURADO'))"
  echo "Antigravity abierto: $(is_antigravity_running && echo 'Sí' || echo 'No')"
  if command -v systemctl >/dev/null 2>&1; then
    echo "--- Servicios systemd --user ---"
    systemctl --user is-active antigravity-sync.timer antigravity-sync-session.service 2>/dev/null || true
    systemctl --user list-timers antigravity-sync.timer --no-pager 2>/dev/null || true
  fi
}

print_usage() {
  cat <<'EOF'
Uso: antigravity-sync <comando>

Comandos:
  setup <URL_REPO_PRIVADO> [gdrive]  Configura Git privado + Google Drive y activa systemd
  pull                               Descarga y fusiona configs y chats (espera red al arranque)
  push                               Sube configs y merge seguro de chats/DB
  auto                               Ciclo automático seguro (pull -> push, usado por systemd)
  status                             Muestra estado del sync y timers
EOF
}

main() {
  local action="${1:-help}"
  shift || true

  case "$action" in
    setup)  cmd_setup "$@" ;;
    pull)   cmd_pull ;;
    push)   cmd_push ;;
    auto)   cmd_auto ;;
    status) cmd_status ;;
    *)      print_usage ;;
  esac
}

main "$@"
