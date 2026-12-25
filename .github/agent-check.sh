#!/usr/bin/env bash
set -euo pipefail
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$repo_root"
case "${#}:${1:-}" in
  1:lint) ;;
  *)
    echo "usage: agent-check.sh lint" >&2
    exit 64
    ;;
esac
command -v uv >/dev/null 2>&1 || exit 127
if [ -n "${XDG_CACHE_HOME:-}" ]; then
  lock_dir="$XDG_CACHE_HOME/labelloop-agent-check"
elif [ -n "${HOME:-}" ]; then
  lock_dir="$HOME/.cache/labelloop-agent-check"
else
  lock_dir="${TMPDIR:-/tmp}/labelloop-agent-check-$(id -u)"
fi
mkdir -p "$lock_dir" || exit 126
[ -d "$lock_dir" ] && [ ! -L "$lock_dir" ] || exit 126
chmod 700 "$lock_dir" || exit 126
if command -v sha256sum >/dev/null 2>&1; then
  lock_key="$(printf '%s\n' "$repo_root" | sha256sum | awk '{print $1}')" || exit 126
else
  lock_key="$(printf '%s\n' "$repo_root" | cksum | awk '{print $1 "-" $2}')" || exit 126
fi
exec 9>>"$lock_dir/$lock_key.lock" || exit 126
flock 9 || exit 126
unset VIRTUAL_ENV
uv sync --frozen --inexact --no-install-workspace --no-progress 9>&- || exit 126
uv run --no-sync ruff check . 9>&-
uv run --no-sync ruff format --check . 9>&-
