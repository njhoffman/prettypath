# prettypath

Open work, in the TODO.md format `todo-status` reads: `(p1)` urgent, `(p2)` normal (the default), `(p3)` low;
one category per item.

Measured 2026-10-26 (lua 5.1 through the luarocks wrapper): 28ms to start, 13-30µs per path with
`--stat_file=false` (15k paths in 0.45s on a busy machine; 20k in 0.26s in an earlier quiet run) and about 100µs with stat on (1.5s). fzx runs it over every file
and directory list (`fzx -m files`, `dirs`, `recent`), so the per-path cost sets how fast big lists appear.
`make bench` (bench/bench.sh; `LUA=luajit` to compare) reports startup and µs per path, in CPU time, on a
fixed generated list; its header shows the load average, since even CPU time varies 2x on a busy machine.
Under luajit all modules load in about 4 ms (iconmap and override about 2 of it) and luv adds nothing measurable, so lazy loading the icon tables was dropped (2026-11-10).

Reviewed: 2026-12-31

## Icons and the devicons sync

- [x] **36 icons use codepoints Nerd Fonts v3 removed.** (p1) [bug] (added 2026-12-31) (done 2026-12-31 10:49) pdf, csv, xml, svg, vue, log, xls and others draw a blank box, or an Arabic or CJK letter.
  Nerd Fonts 3.0 dropped the old Material Design range U+F500 to U+FD46 (moved to U+F0001 and up). Checked against
  the 3.5.1 glyphnames.json: cs, csv, doc, log, material, mint, opus, out, pdf, ppt, prisma, r, rproj, sol, stderr,
  stdout, sublime-completions, sublime-snippet, sv, svg, svh, tbc, tcl, tex, timestamp, tmPreferences, tscn, v, vh, vhd,
  vhdl, vue, webpack, xls, xml, .babelrc. tex, svg, sol, r, webpack and .babelrc are also right-to-left letters, which
  can reorder the text beside them (nvim-web-devicons #80, #192). Fix: the v3 glyph for each (take it from the current
  nvim-web-devicons, or from glyphnames.json by name), and a spec that fails on any icon in U+F500 to U+FD46.
- [x] **Sync icons from nvim-web-devicons with a script.** (p2) [feature] (added 2026-12-31) (done 2026-12-31 11:02) 418 of upstream's 721 name and extension entries have none here.
  bin/filetype-generator.sh only makes the filetypes table; nothing updates the icons. Missing extensions include 7z,
  bz2, zst, docx, xlsx, epub, ipynb, jsonc, jsonl, json5, astro, graphql, gradle, tf, wasm, webm, heic, avif, m4v, aac, srt,
  patch, bak, el, org, m, img; missing names .editorconfig, .dockerignore, .clang-format, Jenkinsfile, PKGBUILD,
  docker-compose.yml, tsconfig.json, tmux.conf, eslint/tailwind/vitest configs. Upstream's 2026 additions: taskfile,
  bitbucket, dune, racket, svx, wgsl, dylib, rbi/rbs. Proposed: a script that prints missing and differing entries (132
  glyphs, 122 colors differ, some on purpose) and writes the missing ones to a generated file under `custom`.
  `make icon-report` over ~/ghq/.../njhoffman and ~/.config: 88% of 123,410 files have an icon (2026-12-31).
- [x] **Compound extensions and name patterns.** (p2) [feature] (added 2026-12-31) (done 2026-12-31 11:02) `foo.d.ts`, `foo.test.ts`, `Dockerfile.dev`, `.env.local` and `libx.so.6` miss their icon.
  devicons.lua's match_icon tries the whole name, then only the text after the last dot, so an entry for `d.ts` or
  `test.js` could never match. Try each longer suffix first (`test.ts`, then `ts`), then the name before its first dot
  as a file name (Dockerfile, .env), and skip numeric endings (`.so.6`, `.log.1`). Upstream added opt-in prefix
  matching in #658; lsd has the same requests (#726, #727, #1127). Mind the per-path cost: `make bench`.
- [x] **User icon overrides without editing the source.** (p2) [feature] (added 2026-12-31) (done 2026-12-31 11:02) changing an icon means editing override.lua, and a reinstall.
  Colors already have PRETTYPATH_COLORS. Decide the form: a file ($XDG_CONFIG_HOME/prettypath/icons, one
  `KEY GLYPH #RRGGBB` per line, or a Lua table) or an environment variable. A bad entry is a warning, as for
  PRETTYPATH_COLORS. fzx's contract output changes only for users who set it. Same request: coreyja/devicon-lookup #490.
- [x] **Icons by file type when a stat runs.** (p3) [feature] (added 2026-12-31) (done 2026-12-31 11:30) fifos, sockets, devices and extensionless executables get the default icon.
  The stat already has the type and mode (utils.file_stat). Only when nothing matched by name, so known types keep theirs.
- [x] **A folder icon color of its own.** (p3) [feature] (added 2026-12-31) (done 2026-12-31 11:30) --colors cannot change icons, and all special directories share one color.
  Add `icon` (one color for all icons) and `folder` to --colors. Related upstream request: nvim-web-devicons #105.
- [x] **Colors for light terminals.** (p3) [feature] (added 2026-12-31) (done 2026-12-31 11:30) the defaults and many icon colors are chosen for a dark background.
  Upstream keeps a second table (lua/nvim-web-devicons/light); a `--theme=light` could load it. Needs the sync script first.
- [x] **nvim-web-devicons' license notice is missing.** (p3) [docs] (added 2026-12-31) (done 2026-12-31 11:02) the icon tables derive from it, and MIT asks for its notice to be kept.
  README credits it, but its copyright line ("Copyright (c) 2023 nvim-tree") is nowhere. Add a THIRD_PARTY file, with
  inspect.lua (its notice is in the file) and the other sources named at the top of iconmap.lua.
- [x] **Commented-out icon entries.** (p3) [refactor] (added 2026-12-31) (done 2026-12-31 11:00) about 460 comment lines at the end of override.lua's tables and 20 atop iconmap.lua are dead data.
  Several hold removed v2 glyphs. Delete them, with the `overriden` spelling in prettypath.lua and the unused `filetypes`
  argument of devicons.override.

## Input and paths

- [x] **Bidi and invisible characters pass through names.** (p2) [bug] (added 2026-12-31) (done 2026-12-31 10:49) a name with U+202E prints raw, so `uni<RLO>gnp.exe` shows as `uniexe.png`.
  utils.printable replaces C0 and C1 controls only. Also replace U+202A to U+202E, U+2066 to U+2069, U+200E, U+200F,
  U+061C, U+2028 and U+2029 in %dir%, %name%, %ext%, %stem% and %target%. %path% stays byte for byte (docs/contract.md).
- [x] **Read errors: a traceback, a core dump, or exit 0.** (p2) [bug] (added 2026-12-31) (done 2026-12-31 10:52) input that cannot be read is not reported properly.
  `prettypath < /` prints a Lua traceback ("Is a directory", bin/prettypath.lua:98); `prettypath -0 < /` exits 0 with no
  output, since records() takes any nil from io.read as the end; `prettypath <&-` aborts in libuv (exit 134, luv 1.53)
  (probably luv's loop taking fd 0). Check the second result of io.read, report `prettypath: read error: ...` and exit 1,
  and check that stdin is open before luv loads. Write errors were fixed the same way in 0.10.0.
- [x] **A NUL in line mode silently cuts the record.** (p3) [bug] (added 2026-12-31) (done 2026-12-31 10:52) `printf 'a.lua\0b.lua\0' | prettypath` prints only a.lua under Lua 5.1.
  io.lines stops at the NUL, so a forgotten -0 (`fd -0 | prettypath`) loses every path but the first. Reading in blocks
  for both modes fixes it and drops the special case; else warn on stderr. Compare speed with `make bench`.
- [x] **`~/x` is not expanded for the stat.** (p3) [bug] (added 2026-12-31) (done 2026-12-31 10:52) `~/.bashrc` with `%size%` prints `-` and is dimmed as missing.
  Lists from shells and history often hold `~`. Expand a leading `~/` for file_stat and link_target only; %path% stays as given.
- [x] **`.//a.lua` is shown as `/a.lua`.** (p3) [bug] (added 2026-12-31) (done 2026-12-31 10:52) a relative path looks absolute.
  parse_path strips `./` once; strip `^%./+` instead. `find .//` and joined paths (`$dir//file`) produce these.
- [x] **--field takes inf and hex.** (p3) [bug] (added 2026-12-31) (done 2026-12-31 10:52) `--field=inf` and `--field=0x2` are accepted, and inf decorates nothing.
  opts.lua uses tonumber and math.floor; require `^-?%d+$` and not 0.
- [x] **`--format FORMAT` with a space.** (p3) [feature] (added 2026-12-31) (done 2026-12-31 11:30) only `--format=FORMAT` works; the other form says it needs a value.
  fd, fzf and rg take both. Every valued switch could take the next argument (BOOL ones only after `=`: `--dirs x` is
  ambiguous, as in eza #1864). Also `--` as the end of switches.

## Metadata, widths and color

- [x] **Emoji widths are wrong in padded columns.** (p2) [bug] (added 2026-12-31) (done 2026-12-31 10:50) `%name:20%` misaligns names with a rocket, a green circle or a joined emoji.
  char_width in utils.lua has no U+1F680 to U+1F6FF or U+1F7E0 to U+1F7EB, nor the wide characters below U+1F300 (U+231A,
  U+2705, U+2B50), and counts a joined emoji (woman + ZWJ + laptop) as 4 columns. Take the ranges from Unicode's
  EastAsianWidth, and treat a ZWJ sequence as 2. Not all terminals agree on ZWJ: check tmux and fzf first.
- [x] **%mode% shows a symlink's target.** (p3) [bug] (added 2026-12-31) (done 2026-12-31 10:50) the help says "as ls -l shows them", but a link prints `-rw-r--r--`, never `lrwxrwxrwx`.
  file_stat follows links, so the `link` entry of type_chars is unreachable; a broken link prints `-` though lstat
  has its mode and owner. Use fs_lstat for %mode% and %owner%, at one more call per path only when they are in the format.
- [x] **1048575 bytes prints as "1024 KB".** (p3) [bug] (added 2026-12-31) (done 2026-12-31 10:51) lua-filesize picks the unit before it rounds; the same at 1024 MB.
  The library's last release is 0.1.1 and we use one call of it. A small local function fixes this, drops a dependency
  and allows fixed decimals so columns line up.
- [x] **Help says times print "45s"; the code prints "now".** (p3) [docs] (added 2026-12-31) (done 2026-12-31 10:50) the %access_ago%, %mod_ago% and %create_ago% pages list a form that does not exist.
  format.lua's span has no seconds unit: under 45 s is "now". Fix the three texts in cli.lua, then `make readme`.
- [x] **Truncate long tokens.** (p3) [feature] (added 2026-12-31) (done 2026-12-31 11:30) a width only pads, so one long name breaks the columns.
  For example `%name:-30.30%` (printf's precision), cut by display width with an ellipsis; `%dir%` might cut in the middle.
- [x] **Color names from LS_COLORS.** (p3) [feature] (added 2026-12-31) (done 2026-12-31 11:30) fzf-tab and ls color names by type, prettypath uses one color for all.
  Opt-in (`--colors=name:ls`), so fzx's rows stay as they are. Match extensions without case (see eza #1576).

## Speed

- [x] **Faster startup and less work per path.** (p2) [perf] (added 2026-12-31) (done 2026-12-31 11:00) startup is 9 ms and a path costs about 14 µs without a stat, 25 µs with one (Lua 5.1).
  Every list fzx shows pays both. Found by profiling 0.11.1: see the before and after table in the changelog entry.

- [x] **Modules are parsed from source on every start.** (p2) [perf] (added 2026-12-31) (done 2026-12-31 11:42) about 3 of 8 ms, mostly the icon tables.
  Precompile them in `make install` for each interpreter, with the sources when none matches.
## Library, tests, docs and CI

- [x] **bash and fish do not complete tokens or colors.** (p2) [bug] (added 2026-12-31) (done 2026-12-31 10:53) README and `completion --help` say the completions offer them; only zsh does.
  The generated bash script has `--format) COMPREPLY=()` and the same for --colors; fish offers no values for either,
  and gives --color's values no descriptions. Complete them, or correct both texts. Add specs beside the zsh ones.
- [x] **pretty_path ignores every per-call option but format.** (p3) [feature] (added 2026-12-31) (done 2026-12-31 11:30) `pretty_path(p, { color = "never" })` still prints escapes, with no error.
  Only user_opts.format is read. Honor color, base, home_name and time_format per call, or raise on an unknown key.
- [x] **CI actions are several majors behind.** (p3) [chore] (added 2026-12-31) (done 2026-12-31 11:30) checkout v4 (now v7), gh-actions-lua v10 (v13), gh-actions-luarocks v4 (v6), stylua-action v4 (v5).
  Bump them and add .github/dependabot.yml, as nvim-web-devicons did in 2026-12.
- [x] **fish completions are not installed.** (p3) [chore] (added 2026-12-31) (done 2026-12-31 11:30) `make install-docs` writes the man page and the zsh and bash scripts only.
  Add ~/.config/fish/completions/prettypath.fish when fish is installed. Its two specs are skipped on this machine (no
  fish), so only CI runs them.
- [x] **bin/prettypath_test.lua overlaps the specs.** (p3) [chore] (added 2026-12-31) (done 2026-12-31 11:30) a manual format printer that needs the checkout or an install on LUA_PATH.
  Remove it (and its CLAUDE.md lines), or make it a `make demo` that covers the newer tokens.

## Completed

### 10. Help format (2026-12-12) (completed 2026-12-12)

- [x] **Help and completion in help-format v1, with its completion data.** (p2) [feature] (added 2026-12-12) (done 2026-12-12 06:00)
  `prettypath`: the "--help format" and its "Completion data" rule in `~/.claude/CLAUDE.md` (settled with
  the musicman and fzf-tab sessions, 2026-12-11/12; fzf-tab's list and previews read it):
  - `--help`, `SUB --help`, `-h` and `help SUB` the same text: line 1 `NAME [SUB] - summary` (at most
    70 characters, no final period), then Usage, Description, Commands, Arguments, Switches,
    Environment, Files, Examples, See also; colored when it can be (CLICOLOR_FORCE, NO_COLOR),
    width from FZF_PREVIEW_COLUMNS/COLUMNS, under 300 ms (timed in the tests), no side effects.
  - A man page and zsh and bash completions from the same spec as the help; a test fails when one
    is missing or out of date.
  - Every completion item has a description and something to preview: subcommands their line-1
    summary and help, switches their Switches entry, literal values (modes, names, fields) a
    one-line summary and a `prettypath help TOPIC` page (help-format v1: Usage, Description, Examples;
    an unknown topic exits non-zero). Subcommands and switches in separate completion groups.
  - Fields, where there are any: `FIELD:VALUE` filters (`~FIELD:VALUE` excludes), `FIELD=VALUE`,
    `FIELD=+VALUE`, `FIELD=-VALUE` assign.
  - Examples: 2 to 5 whole commands starting with the tool's name, copyable as typed, each with
    its explanation at indent 6; fzf-tab's examples group offers them as completions.
  When it lands, `~/.shell`'s `ftb_help_preview_commands` (zsh/plugin-configs/fzf-tab.zsh) gets
  `prettypath`, so fzf-tab previews their help.
