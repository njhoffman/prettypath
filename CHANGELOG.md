# Changelog

All notable changes to prettypath are recorded here, in the [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
format. Versions before semantic versioning were published only as luarocks dev rockspecs (dev-2 to dev-4)
and were never tagged; their history is summarized at the end of 0.1.0.

## [Unreleased]

## [0.13.1] - 2026-12-31

### Changed
- `make install` precompiles the modules for `lua5.1` and, when installed, `luajit`: each start takes about a third less. Run it again after a LuaJIT upgrade; until then the sources are used.

## [0.13.0] - 2026-12-31

### Added
- `--theme=light` (or `PRETTYPATH_THEME=light`): darker text colors, and icon colors darkened until they read on white.
- `--colors` takes `icon` and `folder`, and `name:ls`, which colors names from `LS_COLORS`.
- A second number in a width cuts long text: `%name:-30.30%`, `%dir:.40%`; paths and directories are cut in the middle.
- Executables, fifos, sockets and devices whose name has no icon get one for their type, when the file is stat'ed.
- A switch can take its value as the next argument: `--format FORMAT`, `--color never`.
- Library: `pretty_path(path, { color = "never" })` and most other options work for one call.
- `make install` installs the fish completions too (`~/.local/share/fish/vendor_completions.d`).

### Changed
- Library: an unknown or wrong option in a call is an error; it was ignored.
- bin/prettypath_test.lua is now scripts/demo.lua, run by `make demo`; it prints every format token.
- CI runs on the current versions of its actions, kept up to date by dependabot.

## [0.12.0] - 2026-12-31

### Added
- About 400 icons from the current nvim-web-devicons for types that had none (7z, docx, ipynb, tf, `.editorconfig`,
  `tsconfig.json`, `Jenkinsfile` and others). `make sync-icons` brings in new ones; existing icons stay as they were.
- `foo.test.ts` and `foo.d.ts`, `Dockerfile.dev`, `.env.local` and `libx.so.6` get their icon: a name is matched whole, then by its
  longest known ending, then by its part before the first dot, then without version numbers.
- Your own icons in `~/.config/prettypath/icons`, one `KEY GLYPH [#RRGGBB]` per line, for extensions, file names and directories
  (`prettypath help icons`).
- THIRD_PARTY.md, with the notices of nvim-web-devicons and inspect.lua.

### Changed
- Faster (Lua 5.1, 20,000 paths, against 0.11.1): about 15% less time to start, 40% less per path (18 to 11 µs), 20 to 30% less
  when files are stat'ed.
- Rows of a slow source show as soon as their input arrives, without `--line-buffered` too.

## [0.11.1] - 2026-12-31

### Fixed
- 36 icons (pdf, csv, xml, svg, vue, log, xls, cs, tex and others) used glyphs that Nerd Fonts v3 removed and showed as a
  blank box or a stray letter; they now use the current ones, in the same colors.
- Names with characters that reorder the text (U+202E and the other bidi controls, U+2028, U+2029) print them as `?` in every
  token but `%path%`: a file could look like a `.png` and be an `.exe`.
- Padded columns (`%name:20%`) line up with emoji: rockets, colored circles, check marks and stars count as two columns, and
  a joined emoji or a skin tone as one picture.
- `%mode%` and `%owner%` show a symlink's own (`lrwxrwxrwx`), as `ls -l` does, for a broken one too; they showed its
  target's, or `-`.
- The help of `%access_ago%`, `%mod_ago%` and `%create_ago%` says a time under 45 seconds prints as `now` (it said `45s`).
- `%size%` rounds up into the next unit: 1048575 bytes print `1 MB`, not `1024 KB`.
- Input that cannot be read (a directory, a closed stdin) is an error with a message and exit 1; it was a Lua traceback, a crash
  in luv, or, with `-0`, exit 0 without output.
- A line with a NUL in it stays one line, whole; under Lua 5.1 everything after the NUL was dropped (`fd -0 | prettypath`
  showed one path). `-0 --line-buffered` prints each path of a slow source as it comes.
- Paths that start with `~/` are found under HOME for `%size%`, `%mod%` and the other metadata; they showed as missing.
- `.//a.lua` shows as `a.lua`, not `/a.lua`.
- `--field` takes whole decimal numbers only (`inf`, `0x2` and `1.0` were accepted).
- The bash and fish completions offer format tokens in `--format` and color names in `--colors`, as the zsh one does, and fish
  describes the values of `--color`, `--stat_file` and `--output_stats`.

### Removed
- The `lua-filesize` dependency: prettypath formats sizes itself.

## [0.11.0] - 2026-12-12

### Added
- Help in the help-format v1 layout: `prettypath --help` with Usage, Description, Commands, Format tokens,
  Switches (allowed values and defaults last, in parentheses), Environment and Examples; colored on a terminal
  or with `CLICOLOR_FORCE=1` (`NO_COLOR` turns it off), as wide as `FZF_PREVIEW_COLUMNS`, `COLUMNS` or the
  terminal (at most 100, else 80).
- `prettypath help [COMMAND | TOPIC]`: a page for each command (`COMMAND --help` and `COMMAND -h` print the
  same), for `format`, `color`, `colors`, `stat_file` and `output_stats`, and for every format token
  (`prettypath help %size%`, or `size`). An unknown command or topic exits 2 with a message on stderr.
- `prettypath manpage` prints the man page; `make install` writes it to `~/.local/share/man/man1/prettypath.1`
  and the zsh and bash completions to `~/.local/share/zsh/site-functions/_prettypath` and
  `~/.local/share/bash-completion/completions/prettypath` (`DATA_HOME=DIR` to change it).
- The completions offer `manpage` and `help` and its topics, a description for every value of `--color`,
  `--stat_file` and `--output_stats`, the names of `--colors` (and `none`), and format tokens after a `%` in
  `--format`; zsh gives commands, switches, topics, tokens, shells and color names a group each.
- `make readme` writes README.md's usage block from the help; a spec fails when it is out of date.

### Changed
- The help, man page, README usage and the three completion scripts all come from the spec in
  prettypath/cli.lua.
- A word before `--help` that is not a command (`prettypath foo --help`) is an error (exit 2) instead of
  printing the help.

## [0.10.0] - 2026-12-10

### Added
- `--colors=name:#a9b665,dir:none` changes the colors of `dir`, `name`, `missing`, `score`, `date` and `size`;
  `$PRETTYPATH_COLORS` takes the same.
- Tokens `%ext%`, `%stem%`, `%mode%` (`-rw-r--r--`), `%owner%` and `%target%` (a symlink's).
- A width pads a token to columns: `%size:8%` right-aligned, `%name:-30%` left-aligned.
- Folder icons for known directory names (`.git`, `node_modules`, `.config`, `Downloads`, `docs`, `test`, ...).
- Icons for Fortran, Cython, Python wheels, NumPy files, Justfile, go.mod and others.
- `make rockspec` writes a release rockspec; `just lint`; docs/contract.md, what fzx relies on.

### Changed
- `%create%` and `%create_ago%` show the creation time, as documented; they showed the change time, which a
  chmod updates.
- `%size%` of a directory prints `-`.
- Relative times: a month is `mo` (`3m ago` was minutes or months), one of a unit has its number (`1m ago`,
  not `m ago`), and a time in the future reads `in 2d`.
- Control characters in names show as `?` in `%dir%` and `%name%`, so a filename cannot drive the terminal;
  `%path%` is exact. The CR of a CRLF list is dropped (not with `-0`).
- `make install` uses a LuaJIT whose command is `lua` when there is no `luajit`.
- The rockspec asks for Lua 5.1 (or LuaJIT), as documented.

### Fixed
- `--version` printed 0.8.1 in 0.9.0.
- Icons match without regard to case (`IMG_1.JPG`, `notes.MD`).
- `--output_stats` counts missing files in the total; the percentage could be negative.
- A write error other than a closed pipe (a full disk) exits 1 with a message instead of 0.
- `--base` takes `.` and `./src`, and a relative base matches absolute paths.
- A `HOME` with a trailing slash is shown as `~`.
- `--time_format='*t'` is refused instead of printing a table address.
- A symlink to a target that cannot be read no longer looks broken.
- `just install-check` fails when the installed version is not the checkout's, so deploy updates it.
- `make icon-report` takes relative directories.

### Removed
- The unused icon sets (`prettypath.nonicons`, `prettypath.override_materialicons`, `override_nonicons`,
  `override_webicons`) and `prettypath.format`'s `nop`.

## [0.9.0] - 2026-11-14

### Added
- `just install` runs `make install` (the `luarocks --local` rock and its launcher), after checking
  that luarocks is there; `just install-check` exits 1 when the launcher or the rock is missing.
  `~/.shell`'s `deploy --with repos` runs them on each host.

## [0.8.1] - 2026-11-10

### Fixed
- `devicons.get_by_filetype(ft)` (library only; the CLI does not use it) works from a filetypes table rebuilt
  with bin/filetype-generator.sh against the current nvim-web-devicons: 118 vim filetypes, each mapped to a
  name that has an icon. It gains `gitignore`, `typst`, `po`, `env` and 24 others; `fortran` no longer
  gets the F# icon; and 69 keys that were not vim filetypes (`png`, `jpg`, `Brewfile`, `LICENSE`, ...)
  are gone.
- bin/filetype-generator.sh detects filetypes without running filetype plugins or the user's nvim config,
  which printed errors and slowed every run.

## [0.8.0] - 2026-11-10

### Added
- `--time_format=FORMAT` sets the strftime format of `%access%`, `%mod%` and `%create%` (default `%x %X`, as
  before); an empty one fails up front.
- With a stat, a symlink whose target is gone gets a broken-link icon (dimmed like a missing path) instead of
  looking like any missing file.
- `make test-luajit` runs the suite, the CLI it starts included, under luajit; the specs take the interpreter
  from `LUA`.
- CI: lint, the format check and the suite under lua 5.1 and luajit on every push and pull request.

### Changed
- `%size%` and the date tokens are colored with `colors.size` and `colors.date` from opts.lua (they printed
  plain; the options were unused), and the `-` for one without data is dimmed. `--color=never` and `256`
  apply as to the rest.
- bin/filetype-generator.sh reads the icon names from a clone of the current nvim-tree/nvim-web-devicons in
  a headless nvim (`NVIM`, `DEVICONS_REPO`); it fetched one file of the old repo, which the plugin has since
  split into modules, and ran a fixed /usr/bin/nvim.

## [0.7.2] - 2026-11-10

### Fixed
- `$HOME` itself is shown as `~` (`%name%` "~", `%dir%` empty), as zoxide and fzx's dirs list it; it showed as
  `/home/` and the user name. With `--base` set to `$HOME`, the base rule (its name) still wins.
- An empty line (or empty `--field` field, or empty `-0` record) prints empty, instead of the default icon.
- A score before a relative path (`3 src/a.lua`) is read when the format shows `%score%`; before, only a
  score before an absolute path was. Without `%score%`, a name that starts with a number and a space
  (`2024 report.pdf`) stays one name.

## [0.7.1] - 2026-11-10

### Added
- LICENSE (MIT), the terms the rockspec and README already named.

## [0.7.0] - 2026-11-10

### Added
- README.md: install, options, format tokens, examples, shell completion, icon customization, the library API
  and the `--version` contract; a spec keeps it in step with the options and tokens.
- `make icon-report DIRS="..."` prints icon coverage over real listings and the most common types without
  an icon (`TOP=` sets how many).
- `make` alone runs lint and the tests; `make check` adds the format check.

### Changed
- `--output_stats` in `--help` says the report goes to stderr.
- `make format` and `make format-check` leave the generated icon data alone (`.styluaignore`), and the four
  code files that were not stylua-formatted are now.
- `make lint` also covers prettypath.lua and every script in bin/, and passes with no warnings.
- override_materialicons.lua and override_webicons.lua return their icon tables (as override.lua does), so
  either can be loaded as an alternative set; they are still not loaded by default.

### Fixed
- The `Gemfile` entries in override.lua apply (their keys ended in a literal `$`, which no name matches).

### Removed
- `prettypath_test` is no longer installed as a command (the script stays in bin/ for development), and the
  rockspec no longer installs the bin scripts as Lua modules. Reinstalling removes the old `prettypath_test`.
- install.sh (built a rockspec that no longer exists; `make install` replaces it, `make icon-report` its
  stats runs), the empty prettypath/test.lua, and the Makefile's leftover targets from another project
  (docs, man pages, website, standalone, coverage).
- nonicons.lua's unused codepoint table and generator, and iconmap.lua's undefined `directory_icon`.

## [0.6.0] - 2026-11-10

### Added
- Icons for common types that had none, found by `--output_stats` over a 280k-file listing: object files and
  libraries (`.o`, `.a`, `.so`), automake and make files (`.am`, `.in`, `.Po`, `.make`, `.mk`), build output
  (`.out`, `.timestamp`), config formats (`.properties`, `.config`, `.rasi`, `.reg`), translations (`.po`),
  Sublime/TextMate snippets, binary data (`.msgpack`, `.parquet`, `.rmeta`), `.gitkeep`, `.cheat`, `.bats`,
  and a palette icon for color schemes (`.itermcolors`, `.colors`, `.colorscheme`, `.termcolors`, `.xrdb`,
  `.theme`). Each reuses the icon of a type of the same kind.

### Fixed
- The hand-picked icons in override.lua (mp3, wav, zip, tar) are used again; generated entries for the same
  keys had replaced them.
- zsh completion offers the other options after `-0` (it treated `-0` like `--help`, which ends the command).
- `make test` works in a plain shell: the test targets load the luarocks paths themselves.

## [0.5.0] - 2026-11-10

### Added
- `-0` / `--null` reads and writes NUL-separated records (`fd -0`, `find -print0`, `fzf --read0`), for names
  with newlines. A last record without a NUL counts.
- When a file is statted anyway (`--stat_file=true`, or a size or date token), a directory gets the folder
  icon and directory colors without a trailing `/`; a symlink to a directory counts as one.
- `--color=256` prints xterm-256 escapes for terminals without truecolor: each icon's curated 256-color
  value, and the nearest match for other colors. The default stays truecolor.
- `--help` documents the `--version` output (`prettypath X.Y.Z`, semantic versioning since 0.1.0) as what
  callers compare to check for a feature.

### Fixed
- With a stat, an explicit type (`--dirs`, `pretty_file`) is no longer replaced by the file's stat type.
- `--line-buffered` flushes after every record, which also covers NUL-ended ones.

### Removed
- The unused `force_256` option in opts.lua (`--color=256` replaces it).

## [0.4.0] - 2026-11-10

### Added
- `--line-buffered` sends each line as soon as it is made, so fzf on a slow source shows rows as they come.
- Option names take `-` and `_` alike (`--stat-file`, `--output-stats`).

### Changed
- An unknown option (`--colr=never`, `-x`), a stray argument (`prettypath *.lua`; paths come on stdin), a bare
  option that needs a value (`--format`) and a boolean that is not one (`--dirs=x`) now fail with exit status 2
  and a message, instead of being ignored or read as false.
- `--output_stats` writes its report to stderr, so `prettypath --output_stats | fzf` gets only the paths, and
  times the run in microseconds instead of whole seconds.
- `color_name` in opts.lua is a plain boolean like `color_icon`: true (the default, same output as before)
  colors the name, false prints it plain. The unimplemented 0-100 scale is gone.

### Fixed
- `--output_stats` on empty input prints `-` for the percentage and average instead of `nan`.
- A missing file's name gets the missing color whenever names are colored.

## [0.3.0] - 2026-11-10

### Added
- `make install` installs with luarocks and then replaces the luarocks wrapper with a launcher
  (scripts/install-launcher.sh) that runs prettypath under luajit when it is installed (about twice as fast
  per path) and lua5.1 otherwise, with the module paths set directly instead of through luarocks.loader, so
  it also starts sooner. `PRETTYPATH_LUA=interpreter` picks the interpreter; `LUAROCKS="luarocks"` installs
  into the system tree. A plain `luarocks make` still works and keeps the wrapper.

## [0.2.1] - 2026-11-10

### Added
- `make bench` reports startup and µs per path in CPU time (stat auto, true and false, and a metadata format) over
  a fixed generated list of 20k files, directories and missing paths; `LUA=luajit`, `PATHS` and `RUNS`
  adjust it. It replaces the Makefile's leftover bench and prof targets.

## [0.2.0] - 2026-11-10

### Added
- `--base=DIR` shows directories under DIR relative to it in `%dir%` (`~` and trailing slashes allowed);
  `%path%` is unchanged.
- `--dirs` treats every path as a directory, for lists that do not end directories with `/` (zoxide).
- `--field=N` decorates one field of each line and passes the others through; `-1` is the last field, and a
  line without field N is printed unchanged. `--delimiter=D` sets the separator (default tab; `\t` works
  as typed). Library callers get the same through `pretty_line`.
- `--color=always|never|auto` and `NO_COLOR`: `never` drops the color escapes but keeps the icons, `auto`
  colors only when stdout is a terminal. The default stays `always` (prettypath usually feeds fzf through a
  pipe), or `never` when `NO_COLOR` is set; an explicit `--color` wins.
- `prettypath completion bash|zsh|fish` prints a completion script for options, their values and directories
  for `--base`; `--help` says how to install each.
- Flags can be given bare: `--dirs` is `--dirs=true`.

### Changed
- An invalid `--color`, `--field` or `--delimiter` fails up front with exit status 2, like an unknown format
  token.

### Fixed
- `%size%`, `%mod%`, `%access%`, `%create%` and their `_ago` forms print `-` for a missing file or with
  `--stat_file=false`. Before, `%size%` left the whole line unformatted, `%mod%` printed the current time
  and `%mod_ago%` printed "57y ago".

## [0.1.0] - 2026-11-10

First semantic version; `--version` now prints `prettypath 0.1.0`.

### Changed
- `--stat_file` takes `auto`, the new default: files are statted only when the format has a metadata token
  (`%size%`, `%access%`, `%mod%`, `%create%` and their `_ago` forms). Formats without one run about three
  times faster and no longer dim missing files; pass `--stat_file=true` to keep the old behavior.
- `--output_stats` is the only thing that collects the unassigned and missing path lists; without it a long
  run no longer keeps every such path in memory.
- `require("prettypath")` from other Lua code no longer reads the host program's `arg` as prettypath
  options; the CLI applies its arguments with `opts.apply_args(arg)`.

### Fixed
- `pretty_dir` and `pretty_file` return the formatted string instead of nothing.
- The CLI loads one copy of each module, found next to the script, so it also runs from any directory.
- The rockspec installs `prettypath.override_materialicons` and `prettypath.override_webicons`.

### Fixed (earlier, unreleased dev versions)
- A `%` in a file name or path is kept in the output instead of being dropped.
- Paths directly under `/`, relative paths, `./` paths and paths with a trailing `/` (marked as directories)
  are formatted instead of rejected.
- `$HOME` is replaced by `~` only as a literal prefix of the directory.
- `--stat_file=false` and `--output_stats=false` now turn the options off (any string used to count as true).
- Only `%token%` is read as a token; other text in `--format`, `%` included, is printed as is.
- An unknown format token fails once at startup with exit status 2, instead of on every line.
- A line that fails to format is printed unchanged, with one warning on stderr, so output keeps one line per
  input line; a closed pipe ends the run quietly.

### Changed
- Formats are compiled once and color escapes cached, cutting the per-path cost.

### Added (dev-4)
- `-h/--help` and `-v/--version`.
- busted test suite, luacheck, stylua, luacov and editorconfig setup.

### Added (dev-3 and earlier)
- CLI that reads paths from stdin and prints them with devicons and truecolor ANSI colors.
- `--format` tokens for path, icon, dir, name, score, size and access/modify/create times (absolute and
  relative), and `--output_stats` with counts of missing and unassigned paths and timing.
- Icon overrides in prettypath/override.lua.
