#!/usr/bin/env bash
# Helpers for install.sh and uninstall.sh. Source this file; do not run it.

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  printf 'source this file; do not run it\n' >&2
  exit 1
fi

log() { printf '%s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

run() {
  if [[ "${DRY_RUN:-0}" == 1 ]]; then
    printf 'dry-run:'
    printf ' %q' "$@"
    printf '\n'
    return 0
  fi
  "$@"
}

is_live_home() {
  local live target
  live="$(cd "$HOME" && pwd)"
  target="$(cd "$TARGET_HOME" && pwd)"
  [[ "$live" == "$target" ]]
}

backup_file() {
  local path="$1"
  [[ -e "$path" ]] || return 0
  if [[ "${DRY_RUN:-0}" == 1 ]]; then
    log "would back up $path"
    return 0
  fi
  local rel dest
  rel="${path#"$TARGET_HOME"/}"
  dest="${BACKUP_DIR:?}/$rel"
  if [[ -e "$dest" ]]; then
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  cp -a "$path" "$dest"
  log "backed up $path"
}

remember() {
  printf '%s=%q\n' "$1" "$2" >> "${STEP_ENV:?}"
}

write_if_changed() {
  local dest="$1"
  local mode="$2"
  local tmp
  tmp="$(mktemp)"
  cat > "$tmp"
  if [[ -f "$dest" ]] && cmp -s "$tmp" "$dest"; then
    rm -f "$tmp"
    if [[ "$DRY_RUN" == 0 ]]; then
      chmod "$mode" "$dest"
    fi
    log "unchanged $dest"
    return 0
  fi
  backup_file "$dest"
  if [[ "$DRY_RUN" == 1 ]]; then
    log "would write $dest"
    rm -f "$tmp"
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  log "wrote $dest"
}

install_file() {
  local src="$1"
  local dest="$2"
  local mode="$3"
  if [[ ! -f "$src" ]]; then
    printf 'missing %s\n' "$src" >&2
    exit 1
  fi
  if [[ -f "$dest" ]] && cmp -s "$src" "$dest"; then
    if [[ "$DRY_RUN" == 0 ]]; then
      chmod "$mode" "$dest"
    fi
    log "unchanged $dest"
    return 0
  fi
  backup_file "$dest"
  if [[ "$DRY_RUN" == 1 ]]; then
    log "would install $dest"
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  cp "$src" "$dest"
  chmod "$mode" "$dest"
  log "installed $dest"
}

remove_path() {
  local path="$1"
  [[ -e "$path" || -L "$path" ]] || return 0
  backup_file "$path"
  if [[ "$DRY_RUN" == 1 ]]; then
    log "would remove $path"
    return 0
  fi
  rm -rf "$path"
  log "removed $path"
}

ours() {
  local path="$1"
  [[ -f "$path" ]] || return 1
  grep -q 'X-GrokBot-Setup=1' "$path"
}

json_get() {
  local key="$1"
  python3 -c 'import json,sys
data=json.load(sys.stdin)
val=data.get(sys.argv[1], "")
if val is None or val is False:
    val=""
print(val)' "$key"
}

run_step() {
  local name="$1"
  shift
  log ""
  log "== $name =="
  local envf rc
  envf="$WORKDIR/step.env"
  : > "$envf"
  set +e
  (
    set -euo pipefail
    export STEP_ENV="$envf"
    "$@"
  )
  rc=$?
  set -e
  if [[ -s "$envf" ]]; then
    set -a
    # shellcheck disable=SC1090
    source "$envf"
    set +a
  fi
  if [[ "$rc" -eq 0 ]]; then
    SUMMARY_OK+=("$name")
  elif [[ "$rc" -eq 10 ]]; then
    SUMMARY_SKIP+=("$name")
  else
    SUMMARY_FAIL+=("$name")
    log "step failed: $name (exit $rc)"
  fi
}
