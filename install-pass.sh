#!/usr/bin/env bash
set -euo pipefail

# ===== config =====
LP_DIR="${HOME}/.password-store-LP"
PERSONAL_DIR="${HOME}/.password-store-Personal"
MISC_DIR="${HOME}/.password-store-Misc"

# You can pre-set GPG_ID via env, e.g.:
#   GPG_ID="you@domain.com" bash setup-pass-multi.sh
GPG_ID="${GPG_ID:-}"

# ===== helpers =====
have() { command -v "$1" >/dev/null 2>&1; }

say() { printf "\033[1;32m==>\033[0m %s\n" "$*"; }
warn() { printf "\033[1;33m!!\033[0m %s\n" "$*"; }

# ===== install deps =====
if ! have brew; then
  warn "Homebrew not found. Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

say "Installing gnupg, pass, pinentry-mac..."
brew install gnupg pass pinentry-mac

# Ensure pinentry-mac is used (GUI prompt on macOS)
GPG_AGENT_CONF="${HOME}/.gnupg/gpg-agent.conf"
mkdir -p "${HOME}/.gnupg"
PINENTRY_BIN="$(brew --prefix)/bin/pinentry-mac"
if ! grep -q "pinentry-program" "${GPG_AGENT_CONF}" 2>/dev/null; then
  say "Configuring gpg-agent to use pinentry-mac..."
  printf "pinentry-program %s\n" "$PINENTRY_BIN" >> "${GPG_AGENT_CONF}"
  gpgconf --kill gpg-agent || true
fi

# ===== choose or create a GPG key =====
if [[ -z "$GPG_ID" ]]; then
  say "Looking for existing GPG keys..."
  gpg --list-secret-keys --keyid-format LONG || true
  echo
  read -rp "Enter the GPG key email or key ID to use (or leave blank to generate): " GPG_ID || true
fi

if [[ -z "$GPG_ID" ]]; then
  say "Generating a new GPG key (RSA 4096, 1y, change later if desired)..."
  cat > /tmp/pass-gpg-batch <<'EOF'
Key-Type: RSA
Key-Length: 4096
Subkey-Type: RSA
Subkey-Length: 4096
Name-Real: Pass Store Key
Name-Email: user@example.com
Expire-Date: 1y
%no-protection
%commit
EOF
  # If you want a passphrase-protected key, remove %no-protection above.
  gpg --batch --gen-key /tmp/pass-gpg-batch
  rm -f /tmp/pass-gpg-batch
  # Grab the new key’s fingerprint/email
  GPG_ID="$(gpg --list-secret-keys --with-colons | awk -F: '/^uid:/{print $10; exit}')"
  say "Using newly generated key: ${GPG_ID}"
fi

# ===== function to init a store dir =====
init_store () {
  local store_dir="$1"
  local gpg_id="$2"

  mkdir -p "$store_dir"
  export PASSWORD_STORE_DIR="$store_dir"

  # Initialize pass store for this directory
  if [[ ! -f "${store_dir}/.gpg-id" ]]; then
    say "Initializing pass store at ${store_dir}"
    pass init "$gpg_id"
  else
    say "Pass store already initialized at ${store_dir}"
  fi

  # Enable git history per store
  if [[ ! -d "${store_dir}/.git" ]]; then
    say "Initializing git repository at ${store_dir}"
    (cd "$store_dir" && git init && git add .gpg-id && git commit -m "Initialize password store")
  fi
}

init_store "$LP_DIR" "$GPG_ID"
init_store "$PERSONAL_DIR" "$GPG_ID"
init_store "$MISC_DIR" "$GPG_ID"

# ===== add aliases to your shell profile =====
PROFILE=""
# prefer zsh on macOS; fallback to bash
if [[ -n "${ZDOTDIR:-}" && -w "${ZDOTDIR}/.zshrc" ]]; then
  PROFILE="${ZDOTDIR}/.zshrc"
elif [[ -w "${HOME}/.zshrc" ]]; then
  PROFILE="${HOME}/.zshrc"
elif [[ -w "${HOME}/.bashrc" ]]; then
  PROFILE="${HOME}/.bashrc"
else
  PROFILE="${HOME}/.profile"
fi

say "Adding pass aliases to ${PROFILE}"
{
  echo ""
  echo "# === pass multi-store aliases ==="
  echo "alias pass-lp='PASSWORD_STORE_DIR=${LP_DIR} pass'"
  echo "alias pass-personal='PASSWORD_STORE_DIR=${PERSONAL_DIR} pass'"
  echo "alias pass-misc='PASSWORD_STORE_DIR=${MISC_DIR} pass'"
} >> "$PROFILE"

say "Done."
echo
echo "Reload your shell or run:  source \"$PROFILE\""
echo
echo "Usage examples:"
echo "  pass-lp insert logpoint/vpn"
echo "  pass-personal generate bank/atm 18"
echo "  pass-misc show sandbox/test"
