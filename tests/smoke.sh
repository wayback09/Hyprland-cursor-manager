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

# Hyprcursor metadata repair: define_size must match the real PNG dimensions.
python3 - "$tmp/meta-theme" <<'PY'
import struct
import sys
import zipfile
import zlib
from pathlib import Path

theme = Path(sys.argv[1])
cursor_dir = theme / "hyprcursors"
cursor_dir.mkdir(parents=True)


def png(width, height):
    raw = b"".join(b"\x00" + b"\x00\x00\x00\x00" * width for _ in range(height))

    def chunk(kind, data):
        body = struct.pack(">I", len(data)) + kind + data
        return body + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw))
        + chunk(b"IEND", b"")
    )


image = png(24, 24)
meta = (
    "resize_algorithm = none\n"
    "hotspot_x = 0.5\n"
    "hotspot_y = 0.5\n"
    "\n"
    "define_size = 16, a.png, 50\n"
    "define_size = 32, b.png, 50  # hand\n"
    "define_override = pointer\n"
)
with zipfile.ZipFile(cursor_dir / "text.hlc", "w") as archive:
    archive.writestr("meta.hl", meta)
    archive.writestr("a.png", image)
    archive.writestr("b.png", image)
PY

fix_hyprcursor_metadata "$tmp/meta-theme"
repaired=$(unzip -p "$tmp/meta-theme/hyprcursors/text.hlc" meta.hl)
grep -q '^define_size = 24, a.png, 50$' <<<"$repaired" || fail "smaller declared size was not corrected"
grep -q '^define_size = 24, b.png, 50  # hand$' <<<"$repaired" || fail "larger declared size or comment was not corrected"
grep -q '^define_override = pointer$' <<<"$repaired" || fail "metadata repair dropped an unrelated line"

# Repair is idempotent.
fix_hyprcursor_metadata "$tmp/meta-theme"
repaired_again=$(unzip -p "$tmp/meta-theme/hyprcursors/text.hlc" meta.hl)
assert_eq "$repaired" "$repaired_again" "metadata repair was not idempotent"

printf 'All smoke tests passed.\n'
