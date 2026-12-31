# The contract with fzx

What [fzx](https://github.com/njhoffman/fzx) relies on (its `lib/pretty.sh` and `shell/fzx.zsh`; its side is
the prettypath part of `docs/design.md` there). spec/contract_spec.lua checks every line of it here, and
fzx's test/pretty.bats ("real prettypath") checks it there against the installed command. A change that breaks
one of these is a breaking change: agree it with fzx first. Current as of prettypath 0.10.0, fzx 0.157.0.

## The version

`prettypath --version` prints exactly `prettypath X.Y.Z`. fzx needs 0.2.0 or later (`--base`, `--dirs`,
`--field`); it treats anything else as no prettypath at all, and remembers the answer per binary (path and mtime).

## The calls

| fzx | runs |
|---|---|
| `fzx::pretty [--dirs] [BASE]` | `prettypath --format=$'%path%\t%icon% %dir%%name%' [--dirs] [--base=BASE]` |
| `fzx::pretty_field N [--dirs] [BASE]` | `prettypath --field=-1 --format='%icon% %dir%%name%' [--dirs] [--base=BASE]` |
| `fzx-jump` | `prettypath --format='  %icon% %dir%%name%'` |

## The guarantees

- One output line per input line, in order, whatever the line holds.
- `%path%` is the path as given, byte for byte (fzx's row id), but for one trailing `/` run and, since 0.10.0,
  a CR at the end of the line.
- A trailing `/`, or `--dirs`, gives the directory icon. Which one depends on the name since 0.10.0 (`.git`,
  `src`, ...); it is the same either way the directory is marked.
- `%dir%` is relative under an absolute `--base`, starts with `~` under `$HOME`, and the base itself shows as its name.
- `--field=-1` changes the last tab-separated field only. Since 0.10.0 a control character (a tab included)
  in `%dir%` or `%name%` prints as `?`, so a display is always one field. Since 0.11.1 so do the characters
  that reorder text (bidi controls such as U+202E) and U+2028 and U+2029.
- Icons may be the user's own (`~/.config/prettypath/icons`, since 0.12.0); a bad line there is a warning on stderr.
- Neither format stats a file, and output is colored into a pipe unless `NO_COLOR` is set (0.10.0: in the
  colors of `PRETTYPATH_COLORS`, where a bad value is a warning on stderr, not a failure; since 0.13.0 `PRETTYPATH_THEME` too).
