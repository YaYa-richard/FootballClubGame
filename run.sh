#!/usr/bin/env bash
set -eu
project_dir="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
cache_root="${XDG_CACHE_HOME:-${HOME}/.cache}"
for candidate in "$cache_root/footballclub-tools/Godot_v4.4.1-stable_linux.x86_64" "$(command -v godot4 || true)" "$(command -v godot || true)"; do
    if [ -n "$candidate" ] && [ -x "$candidate" ] && "$candidate" --version 2>/dev/null | head -n 1 | grep -q '^4\.'; then
        exec "$candidate" --path "$project_dir" "$@"
    fi
done
printf '%s\n' '未找到 Godot 4。请安装 Godot 4，或将 Godot 4 可执行文件加入 PATH。' >&2
exit 1
