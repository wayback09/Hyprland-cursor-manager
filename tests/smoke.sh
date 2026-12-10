#!/usr/bin/env bash
# Non-GUI smoke tests for cursor-manager.
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/cursor-manager-tests.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

export XDG_DATA_HOME="$tmp/data"
export XDG_CONFIG_HOME="$tmp/config"
export XDG_CACHE_HOME="$tmp/cache"
mkdir -p "$XDG_DATA_HOME/icons" "$XDG_CONFIG_HOME/hypr" "$XDG_CACHE_HOME"

# shellcheck source=../cursor-manager
source "$repo_dir/cursor-manager"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

assert_eq() {
    local expected=$1 actual=$2 message=$3
    [[ "$actual" == "$expected" ]] || fail "$message (expected '$expected', got '$actual')"
}

# Theme-name validation.
valid_theme_name "Catppuccin-Mocha_1.0" || fail "valid theme name rejected"
if valid_theme_name "../escape"; then
    fail "path-like theme name accepted"
fi

# find_theme_roots finds both themes and de-duplicates cursors/hyprcursors.
mkdir -p "$tmp/source/theme-a/cursors" "$tmp/source/theme-a/hyprcursors"
mkdir -p "$tmp/source/theme-b/hyprcursors"
mapfile -d '' roots < <(find_theme_roots "$tmp/source")
assert_eq "2" "${#roots[@]}" "find_theme_roots count"
assert_eq "$tmp/source/theme-a" "${roots[0]}" "first theme root"
assert_eq "$tmp/source/theme-b" "${roots[1]}" "second theme root"

# Build a multi-theme ZIP with a symlink and an unrelated top-level folder.
python3 - "$tmp/good.zip" "$tmp/evil.zip" <<'PY'
import stat
import sys
import zipfile

good, evil = sys.argv[1], sys.argv[2]

def symlink(zf, name, target):
    info = zipfile.ZipInfo(name)
    info.create_system = 3
    info.external_attr = (stat.S_IFLNK | 0o777) << 16
    zf.writestr(info, target)

with zipfile.ZipFile(good, "w") as zf:
    zf.writestr("Linux/a/cursors/left_ptr", b"theme-a")
    symlink(zf, "Linux/a/cursors/alias", "left_ptr")
    zf.writestr("Linux/b/cursors/left_ptr", b"theme-b")
    zf.writestr("docs/readme.txt", b"not part of a theme")

with zipfile.ZipFile(evil, "w") as zf:
    zf.writestr("Linux/a/cursors/left_ptr", b"theme-a")
    symlink(zf, "Linux/a/cursors/escape", "../../../../etc/passwd")
PY

mapfile -d '' archive_roots < <(list_archive_roots "$tmp/good.zip")
assert_eq "2" "${#archive_roots[@]}" "archive root count"
assert_eq "Linux/a" "${archive_roots[0]}" "first archive root"
assert_eq "Linux/b" "${archive_roots[1]}" "second archive root"

# Only the selected subtree is extracted, and its prefix is stripped.
mkdir -p "$tmp/extracted"
safe_extract_archive "$tmp/good.zip" "$tmp/extracted" "Linux/a"
assert_eq "theme-a" "$(cat "$tmp/extracted/cursors/left_ptr")" "selected file contents"
[[ -L "$tmp/extracted/cursors/alias" ]] || fail "ZIP symlink was not preserved"
assert_eq "left_ptr" "$(readlink "$tmp/extracted/cursors/alias")" "symlink target"
[[ ! -e "$tmp/extracted/docs" ]] || fail "unselected subtree was extracted"

# Symlinks that escape the theme are rejected.
mkdir -p "$tmp/evil-out"
if safe_extract_archive "$tmp/evil.zip" "$tmp/evil-out" "Linux/a" 2>"$tmp/evil.err"; then
    fail "escaping symlink was accepted"
fi
grep -q "outside the theme" "$tmp/evil.err" || fail "unexpected escaping-symlink error"

printf 'All smoke tests passed.\n'
