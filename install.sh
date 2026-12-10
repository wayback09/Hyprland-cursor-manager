#!/usr/bin/env bash
# Install Hyprland Cursor Manager into a user-local prefix by default.
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
prefix=${PREFIX:-$HOME/.local}
bindir=${BINDIR:-$prefix/bin}
datadir=${DATADIR:-$prefix/share}
appdir=${APPDIR:-$datadir/applications}
desktop_name=hyprland-cursor-manager.desktop

usage() {
    cat <<EOF
Usage: ./install.sh [--uninstall] [--help]

Environment variables:
  PREFIX    Installation prefix for the binary (default: ~/.local)
  BINDIR    Directory for the cursor-manager script (default: \$PREFIX/bin)
  DATADIR   Shared data directory (default: \$PREFIX/share)
  APPDIR    Desktop entry directory (default: \$DATADIR/applications)

Examples:
  ./install.sh
  sudo env PREFIX=/usr/local ./install.sh
  ./install.sh --uninstall
EOF
}

uninstall() {
    rm -f "$bindir/cursor-manager" "$appdir/$desktop_name"
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$appdir" >/dev/null 2>&1 || true
    fi
    printf 'Removed %s\n' "$bindir/cursor-manager"
    printf 'Removed %s\n' "$appdir/$desktop_name"
    printf 'Installed cursor themes and Hyprland settings were left untouched.\n'
}

case "${1:-}" in
    -h|--help)
        usage
        exit 0
        ;;
    --uninstall)
        uninstall
        exit 0
        ;;
    "")
        ;;
    *)
        printf 'Unknown option: %s\n\n' "$1" >&2
        usage >&2
        exit 2
        ;;
esac

if ! command -v yad >/dev/null 2>&1; then
    printf 'warning: yad is not installed. Install it before launching the app.\n' >&2
fi
if ! command -v python3 >/dev/null 2>&1; then
    printf 'warning: python3 is not installed. Archive import needs it.\n' >&2
fi

install -d "$bindir" "$appdir"
install -m 755 "$repo_dir/cursor-manager" "$bindir/cursor-manager"

desktop_tmp=$(mktemp)
trap 'rm -f "$desktop_tmp"' EXIT
sed \
    -e "s|^Exec=.*|Exec=$bindir/cursor-manager|" \
    -e "s|^TryExec=.*|TryExec=$bindir/cursor-manager|" \
    "$repo_dir/$desktop_name" >"$desktop_tmp"
install -m 644 "$desktop_tmp" "$appdir/$desktop_name"

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$appdir" >/dev/null 2>&1 || true
fi

printf 'Installed %s\n' "$bindir/cursor-manager"
printf 'Installed %s\n' "$appdir/$desktop_name"
printf 'Launch it from your application menu or run: cursor-manager\n'
