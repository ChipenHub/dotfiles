#!/usr/bin/env bash
set -eu

if [ "$#" -ne 0 ]; then
  printf 'Usage: %s (no arguments)\n' "$0" >&2
  exit 1
fi

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
exec stow --dir="$PWD" --target="$HOME" --no-folding .
