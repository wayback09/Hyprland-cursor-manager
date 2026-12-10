# Contributing

Thanks for taking a look at Hyprland Cursor Manager.

## Reporting bugs

Please include:

- Your distribution and YAD version (`yad --version`)
- Hyprland version (`hyprctl version`)
- Whether the theme was a folder, ZIP, or TAR archive
- Relevant lines from `~/.cache/cursor-manager.log`

Do not paste entire cursor theme archives or personal configuration files.

## Making changes

- Keep the app self-contained: Bash + Python 3 standard library + YAD.
- Do not add automatic package installation.
- Keep archive extraction safe: reject absolute paths, `..`, device files, and
  symlinks that escape the theme.
- Test both a dual-format theme (XCursor + Hyprcursor) and an XCursor-only
  theme when touching import or conversion code.
- Run the checks before opening a pull request:

```sh
bash -n cursor-manager
./tests/smoke.sh
```

If `shellcheck` is available, please also run it:

```sh
shellcheck cursor-manager install.sh tests/smoke.sh
```

## License

By contributing, you agree that your contributions are licensed under the MIT
License.
