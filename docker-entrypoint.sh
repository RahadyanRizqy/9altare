#!/usr/bin/env bash
set -euo pipefail

log() { printf '[9altare] %s\n' "$*" >&2; }

# Started as root (default) so bind-mounted data volumes can be fixed up, then
# drop to the unprivileged runtime user. Set DROP_PRIVILEGES=0 to stay root.
if [ "$(id -u)" = "0" ] && [ "${DROP_PRIVILEGES:-1}" = "1" ]; then
  DATA_DIR="${DATA_DIR:-/app/data}"
  mkdir -p "$DATA_DIR" /home/9rh/.headroom 2>/dev/null || true
  chown -R 9rh:9rh "$DATA_DIR" /home/9rh 2>/dev/null \
    || log "WARNING: could not chown $DATA_DIR or /home/9rh (read-only mount?)"

  # Some sandboxes (proot-based panel runners, gVisor, restricted seccomp)
  # report uid 0 but block setresuid/setresgid. Probe first, then fall back to
  # running as the current user instead of failing with exit code 127.
  if command -v setpriv >/dev/null 2>&1 \
    && setpriv --reuid=10001 --regid=10001 --init-groups true >/dev/null 2>&1; then
    exec setpriv --reuid=10001 --regid=10001 --init-groups "$0" "$@"
  fi

  log "WARNING: cannot drop privileges in this runtime (setpriv or uid/gid change blocked)."
  log "         Continuing as the current user; set DROP_PRIVILEGES=0 to skip this probe."
fi

# An explicit command (sh, bash, headroom, 9router, ...) replaces the default stack.
if [ "$#" -gt 0 ] && [ "${1#-}" = "$1" ]; then
  exec "$@"
fi

HEADROOM_PORT="${HEADROOM_PORT:-8787}"
HEADROOM_HOST="${HEADROOM_HOST:-0.0.0.0}"
NINEROUTER_PORT="${NINEROUTER_PORT:-20128}"

# 9Router reads INITIAL_PASSWORD on first login when no password hash is stored
# yet, then persists the hash in DATA_DIR. No terminal prompt is ever used.
INITIAL_PASSWORD="${INITIAL_PASSWORD:-}"
export INITIAL_PASSWORD
if [ -z "$INITIAL_PASSWORD" ]; then
  log "WARNING: INITIAL_PASSWORD is empty; 9Router falls back to its default password (123456)."
  log "         Set INITIAL_PASSWORD=... before the first login, especially for remote access."
else
  log "INITIAL_PASSWORD is set (first-login password for 9Router)."
fi

if [ "${HEADROOM_ENABLED:-1}" = "1" ]; then
  if [ -z "${HEADROOM_PROXY_TOKEN:-}" ]; then
    # Headroom refuses a non-loopback bind without auth unless this is set.
    export HEADROOM_ALLOW_UNAUTHENTICATED_BIND=1
    log "WARNING: Headroom proxy listens on ${HEADROOM_HOST}:${HEADROOM_PORT} without a token."
    log "         Publish it on 127.0.0.1 only, or set HEADROOM_PROXY_TOKEN=..."
  fi

  # shellcheck disable=SC2086
  headroom proxy --host "${HEADROOM_HOST}" --port "${HEADROOM_PORT}" ${HEADROOM_ARGS:-} &
  HEADROOM_PID=$!
  log "Headroom proxy started (pid ${HEADROOM_PID}) on ${HEADROOM_HOST}:${HEADROOM_PORT}"
fi

log "Starting 9Router on 0.0.0.0:${NINEROUTER_PORT}"
exec 9router --host 0.0.0.0 --port "${NINEROUTER_PORT}" --no-browser --skip-update "$@"
