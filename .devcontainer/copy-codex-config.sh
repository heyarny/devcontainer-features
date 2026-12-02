#!/bin/sh
set -eu

CDPATH= cd "$(dirname "$0")/.."
source="$HOME/.codex/config.toml"
destination=.codex/config.local.toml

if [ ! -f "$source" ] || [ ! -s "$source" ] || [ -e .codex/skip-config-copy ]; then
    exit 0
fi

if [ -L .codex ] || [ -L "$destination" ] || [ -d "$destination" ]; then
    printf '%s\n' 'Cannot copy Codex config through a symlink or to a directory.' >&2
    exit 1
fi

umask 077
if mkdir -p .codex && temporary=$(mktemp .codex/.config.local.toml.XXXXXX); then
    trap 'rm -f "$temporary"' EXIT
    if cp "$source" "$temporary" && [ -s "$temporary" ] && mv -f "$temporary" "$destination"; then
        exit 0
    fi
fi

printf '%s\n' 'Could not refresh the workspace Codex config.' >&2
[ -f "$destination" ] && [ -r "$destination" ] && [ -s "$destination" ]
