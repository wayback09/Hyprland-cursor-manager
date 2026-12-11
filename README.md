# Hyprland Cursor Manager

[![CI](https://github.com/wayback09/hyprland-cursor-manager/actions/workflows/ci.yml/badge.svg)](https://github.com/wayback09/hyprland-cursor-manager/actions/workflows/ci.yml)

A small YAD GUI for importing, switching, and resizing cursor themes on
Hyprland. It keeps both Hyprcursor and XCursor settings in sync, applies the
cursor live, and saves the choice to `hyprland.conf`.

![Screenshot](docs/screenshot.png)

## Features

- Lists cursor themes installed under `~/.local/share/icons`.
- Imports theme folders and `.zip` / `.tar` / `.tar.gz` / `.tar.xz` / `.tar.bz2`
  archives.
- Shows a chooser when an archive contains several themes, then extracts only
  the theme you selected instead of unpacking the whole archive.
- Preserves themes that ship both `cursors/` and `hyprcursors/`.
- Converts XCursor-only themes with `hyprcursor-util` when it is available, and
  explains how to install it when it is not.
- Repairs Hyprcursor size metadata that disagrees with the packed PNGs, which
  otherwise crops text, hand and resize cursors in Hyprland.
- Applies changes immediately with `hyprctl setcursor`.
- Persists `HYPRCURSOR_THEME`, `HYPRCURSOR_SIZE`, `XCURSOR_THEME`, and
  `XCURSOR_SIZE` in `hyprland.conf`.
- Changes cursor size with an 8–96 px scale, defaulting to the current size
  (normally 24 px).
- Prevents two instances from racing each other.
- Never installs system packages. The only theme-file change it makes is
  correcting generated Hyprcursor size metadata, which stops text, hand and
  resize cursors from being cropped; XCursor artwork is never modified.

## Requirements

- [Hyprland](https://hyprland.org/)
- [YAD](https://github.com/v1cont/yad)
- Python 3 (standard library only) for archive inspection and extraction
- `hyprcursor-util` and `xcur2png` only when importing XCursor-only themes
- `flock` (usually provided by `util-linux`)

Tested with Hyprland 0.55.2 and YAD 14.1 on Debian 13.

Install the GUI dependencies on Debian/Ubuntu:

```sh
sudo apt install yad python3
```

For XCursor-only conversion on Debian 13 (trixie):

```sh
sudo apt install -t trixie-backports hyprcursor-util xcur2png
```

On Arch-based distributions:

```sh
sudo pacman -S yad python hyprcursor xcur2png
```

On Fedora:

```sh
sudo dnf install yad python3 hyprcursor-util xcur2png
```

## Install

```sh
git clone https://github.com/wayback09/hyprland-cursor-manager.git
cd hyprland-cursor-manager
./install.sh
```

This installs:

- `~/.local/bin/cursor-manager`
- `~/.local/share/applications/hyprland-cursor-manager.desktop`

The launcher appears in your application menu alongside other desktop entries,
so it is separate from Waybar.

To install system-wide:

```sh
sudo env PREFIX=/usr/local ./install.sh
```

To uninstall the app (themes and Hyprland settings are left alone):

```sh
./install.sh --uninstall
```

You can also run `./cursor-manager` directly from the repository without
installing it.

## Usage

Start **Hyprland Cursor Manager** from your application menu or run:

```sh
cursor-manager
```

- Select a theme and press **Apply** to switch to it.
- Press **Import…** and choose a theme folder or archive.
- If the source contains multiple themes, pick one from the list.
- Press **Size…** to change the cursor size.

The app writes a managed block at the top of
`~/.config/hypr/hyprland.conf`:

```ini
# Cursor Manager settings (managed automatically)
env = HYPRCURSOR_THEME,Theme-Name
env = HYPRCURSOR_SIZE,24
env = XCURSOR_THEME,Theme-Name
env = XCURSOR_SIZE,24
exec-once = sleep 2 && hyprctl setcursor "Theme-Name" 24
```

Existing `HYPRCURSOR_*` / `XCURSOR_*` theme and size entries, plus the app's own
`exec-once` line, are replaced when settings are saved.

## Importing themes

The importer accepts:

- A theme folder containing `cursors/`, `hyprcursors/`, or both.
- A ZIP or TAR archive containing one or more theme folders.
- Archives with a wrapper directory such as
  `Linux/mocha/my-theme-cursors/`.

Archives are inspected first. If several themes are present, you choose one and
only that subtree is extracted. ZIP and TAR symlinks are preserved, which matters
for XCursor aliases. Extraction rejects absolute paths, `..` traversal, device
files, and symlinks that escape the theme directory.

### XCursor-only themes

Hyprland needs a Hyprcursor version to change the desktop cursor. If a theme
only has `cursors/`, the app runs `hyprcursor-util` to convert it. If the tool
is missing, the import is blocked and instructions are shown. Nothing is
installed and the current cursor is left unchanged.

XCursor themes may declare one nominal size while packing a larger image, and
`hyprcursor-util` copies that nominal size into the generated `meta.hl`. Hyprland
then allocates a surface using the declared size but draws the larger image into
it, which shaves pixels off shapes that touch the image edge. After conversion,
and whenever a theme is applied, the app rewrites those `define_size` values to
the real PNG dimensions. Prebuilt Hyprcursor themes are checked the same way.

## Troubleshooting

- **“Hyprland could not apply…”** — run the app inside a Hyprland session so
  `hyprctl` can reach the compositor. Settings are not changed on failure.
- **Theme has only XCursor files** — install `hyprcursor-util` and `xcur2png`,
  then import the theme again.
- **Text, hand or resize cursors look cut off** — apply the theme again; the app
  repairs Hyprcursor size metadata that disagrees with its PNGs. Apps that were
  already running may keep the old cursor until they are restarted.
- **Already open** — the app uses a lock in `~/.cache`; close the existing
  window and retry.
- **Diagnostics** — conversion and `hyprctl` output is appended to
  `~/.cache/cursor-manager.log`.

## Project layout

```text
cursor-manager                    # the application
install.sh                        # user-local installer
hyprland-cursor-manager.desktop   # desktop entry
docs/screenshot.png               # README screenshot
tests/smoke.sh                    # non-GUI smoke tests
```

## Development

Run the syntax check and smoke tests:

```sh
bash -n cursor-manager
./tests/smoke.sh
```

The smoke tests do not open a window and do not touch your real cursor
settings. They build temporary themes and archives, then check archive
inspection, safe extraction and Hyprcursor metadata repair.

## License

MIT — see [LICENSE](LICENSE).
