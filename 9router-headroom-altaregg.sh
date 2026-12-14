#!/usr/bin/env bash
set -euo pipefail

# 1. Install paket dasar, nvm + Node terbaru, 9router, dan headroom-ai[proxy]
apt-get update && apt-get install -y --no-install-recommends \
  ca-certificates \
  curl \
  git \
  libatomic1 \
  python3 \
  python3-pip \
  python3-venv \
  && rm -rf /var/lib/apt/lists/* \
  && curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/master/install.sh | bash \
  && export NVM_DIR="${NVM_DIR:-$HOME/.nvm}" \
  && [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh" \
  && nvm install node \
  && nvm use node \
  && npm install -g npm@latest 9router \
  && pip install --break-system-packages --no-cache-dir --upgrade pip "headroom-ai[proxy]"

# 2. Pasang & jalankan persistent deployment Headroom ke machine
headroom install apply
headroom install start
headroom install status || true

# 3. Modal question di terminal: port 9router & initial password
read -r -p "Masukkan port untuk 9router [20128]: " ROUTER_PORT
ROUTER_PORT="${ROUTER_PORT:-20128}"

while true; do
  read -r -s -p "Set initial password: " INIT_PASSWORD
  echo ""
  if [ -n "$INIT_PASSWORD" ]; then
    break
  fi
  echo "Password tidak boleh kosong. Silakan coba lagi."
done

while true; do
  read -r -s -p "Konfirmasi password: " CONFIRM_PASSWORD
  echo ""
  if [ "$INIT_PASSWORD" = "$CONFIRM_PASSWORD" ]; then
    break
  fi
  echo "Password tidak cocok. Silakan ulangi."
done

CONFIG_FILE="${HOME}/.ai-router-setup.env"
cat > "$CONFIG_FILE" <<EOF
export APP_PASSWORD="${INIT_PASSWORD}"
export INITIAL_PASSWORD="${INIT_PASSWORD}"
export NINEROUTER_PORT="${ROUTER_PORT}"
export PORT="${ROUTER_PORT}"
EOF
chmod 600 "$CONFIG_FILE"
set -a
# shellcheck disable=SC1090
. "$CONFIG_FILE"
set +a

for rc_file in "$HOME/.bashrc" "$HOME/.profile"; do
  if [ -f "$rc_file" ] && ! grep -q "ai-router-setup.env" "$rc_file"; then
    cat >> "$rc_file" <<EOF

export NVM_DIR="\$HOME/.nvm"
[ -s "\$NVM_DIR/nvm.sh" ] && . "\$NVM_DIR/nvm.sh"
[ -f "$CONFIG_FILE" ] && . "$CONFIG_FILE"
EOF
  fi
done

# 4. Jalankan 9router sesuai port yang dipilih
exec 9router -p "$ROUTER_PORT"