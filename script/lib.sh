#!/usr/bin/env bash
# Shared helpers for dotfiles scripts — source this file, do not execute it.

info()    { printf '  [ \033[00;34m..\033[0m ] %s\n' "$1"; }
success() { printf '  [ \033[00;32mOK\033[0m ] %s\n' "$1"; }
warn()    { printf '  [ \033[0;33m!!\033[0m ] %s\n' "$1"; }
fail()    { printf '  [\033[0;31mFAIL\033[0m] %s\n' "$1"; exit 1; }

# Fingerprint of the first matching GPG secret key.
# Args: gpg_bin [uid]  — a uid (e.g. an email) filters to matching keys.
_first_secret_fpr() {
  local bin="$1"; shift
  "$bin" --list-secret-keys --with-colons "$@" 2>/dev/null \
    | awk -F: '/^sec:/{s=1} /^fpr:/ && s {print $10; exit}'
}

# Toggle git commit signing in ~/.gitconfig.local based on whether a GPG
# secret key exists. Enables commit.gpgsign + user.signingkey when a key is
# found, disables it otherwise. Prefers the key whose UID matches the
# configured git user.email, falling back to the first secret key.
# Self-healing: re-run anytime (bootstrap/update) and it picks up keys
# generated after the initial setup.
# Usage: configure_git_signing [dry_run]
configure_git_signing() {
  local dry_run="${1:-false}"
  local local_config="$HOME/.gitconfig.local"
  local gpg_bin key="" email=""

  gpg_bin="$(command -v gpg || command -v gpg2 || true)"
  email="$(git config --get user.email 2>/dev/null || true)"
  if [ -n "$gpg_bin" ]; then
    # Prefer a key matching the git email, else any secret key.
    [ -n "$email" ] && key="$(_first_secret_fpr "$gpg_bin" "$email")"
    [ -z "$key" ]   && key="$(_first_secret_fpr "$gpg_bin")"
  fi

  if [ -n "$key" ]; then
    if [ "$dry_run" = true ]; then
      info "would enable git commit signing (key ${key:0:16}…)"
      return
    fi
    git config --file "$local_config" commit.gpgsign true
    git config --file "$local_config" user.signingkey "$key"
    success "git commit signing enabled (key ${key:0:16}…)"
  else
    if [ "$dry_run" = true ]; then
      info "would disable git commit signing (no GPG secret key)"
      return
    fi
    git config --file "$local_config" commit.gpgsign false
    git config --file "$local_config" --unset user.signingkey 2>/dev/null || true
    info "no GPG secret key found — git commit signing disabled"
  fi
}
