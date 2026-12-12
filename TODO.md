# prettypath

Open work, in the TODO.md format `todo-status` reads: `(p1)` urgent, `(p2)` normal (the default), `(p3)` low;
one category per item.

Measured 2026-10-26 (lua 5.1 through the luarocks wrapper): 28ms to start, 13-30µs per path with
`--stat_file=false` (15k paths in 0.45s on a busy machine; 20k in 0.26s in an earlier quiet run) and about 100µs with stat on (1.5s). fzx runs it over every file
and directory list (`fzx -m files`, `dirs`, `recent`), so the per-path cost sets how fast big lists appear.
`make bench` (bench/bench.sh; `LUA=luajit` to compare) reports startup and µs per path, in CPU time, on a
fixed generated list; its header shows the load average, since even CPU time varies 2x on a busy machine.
Under luajit all modules load in about 4 ms (iconmap and override about 2 of it; the override_*icons sets are
never loaded) and luv adds nothing measurable, so lazy loading the icon tables was dropped (2026-11-10).

Reviewed: 2026-12-10

## Completed

### 1. Speed (completed 2026-11-10)

- [x] **Stat only when the format needs it** (p1) [perf] (done 2026-11-10 17:25): `--stat_file` defaults to true and triples the
      per-path cost, but only `%size%`, `%mod%`, `%access%`, `%create%` and their `_ago` forms read the stat.
      Default to "auto": stat when the compiled format holds one of those tokens. Callers then stop passing
      `--stat_file=false` (fzx does on every call).
- [x] **No bookkeeping unless --output_stats** (p2) [perf] (done 2026-11-10 17:25): `pretty_path` appends every path without an
      icon to `stats.unassigned` and every missing one to `stats.missing`, for the whole run. A 100k-path
      home directory listing keeps them all in memory to report nothing. Collect only with --output_stats.
- [x] **LuaJIT** (p2) [perf] (done 2026-11-10 17:53): run under luajit when it is installed (the code is 5.1-compatible).
      Checked 2026-11-10 (LuaJIT 2.1, apt): the existing 5.1 luarocks tree (luv 1.51, lua-filesize) loads
      unchanged, and all specs pass under `busted --lua=luajit`. `make bench` CPU time on a loaded machine:
      default format 3.0 vs 6.3-14.6 µs/path, metadata format 11.9 vs 22.6-41.5, stat true 14.4 vs 15.9-32;
      about 2x where formatting dominates, little where stat does. Left: the installed binary is the
      luarocks wrapper, which hardcodes /usr/bin/lua5.1. Done: `make install` writes a launcher
      (scripts/install-launcher.sh) that runs luajit when installed.
- [x] **Start faster** (p3) [perf] (done 2026-11-10 17:53): the luarocks wrapper loads `luarocks.loader` before the script; calling
      lua5.1 directly with the same package paths started 20-55ms sooner in three (noisy) runs. Done: the
      `make install` launcher sets the module paths itself and skips luarocks.loader.
- [x] **Benchmark target** (p3) [test] (done 2026-11-10 17:50): `make bench` over a fixed list (say 20k paths with mixed
      extensions, directories and missing files), reporting startup and µs per path with stat on and off, so
      changes show their cost.
- [x] **Flush policy** (p3) [perf] (done 2026-11-10 18:00): output is block-buffered, which is right for throughput; a
      `--line-buffered` flag for interactive consumers that want the first rows at once (fzf shows the first
      screen sooner on a slow source).

### 2. Interface for callers (completed 2026-11-10)

- [x] **--base DIR** (p2) [feature] (done 2026-11-10 17:44): drop a directory prefix from `%dir%` (shown relative to the base, as
      `fd` and `rg` print). fzx strips `~/base/` from every display line with awk after prettypath.
- [x] **--dirs** (p2) [feature] (done 2026-11-10 17:44): treat every input path as a directory (folder icon, directory colors),
      for lists that do not end directories with "/" (zoxide, fasd, z.lua). fzx appends the slash with sed
      first today.
- [x] **Decorate one field of tabbed input** (p2) [feature] (done 2026-11-10 17:44): `--field N` (with `--delimiter`, default tab)
      formats that field and passes the other fields through, so "score<TAB>path" or "id<TAB>path<TAB>extra"
      lines keep their columns. fzx's dirs and recent modules pipe the paths through prettypath separately
      and join the results back by path with awk.
- [x] **NO_COLOR and --color** (p2) [feature] (done 2026-11-10 17:44): honor NO_COLOR and take `--color=always|never|auto` (auto:
      color when stdout is a terminal); `force_256` in opts.lua is unused, so 256-color terminals get
      24-bit escapes.
- [x] **NUL-separated input** (p3) [feature] (done 2026-11-10 18:05): `-0` / `--null` to read paths separated by NUL (`fd -0`,
      `find -print0`), for names with newlines.
- [x] **Stat-based directory detection** (p3) [feature] (done 2026-11-10 18:05): when stat runs anyway, mark directories from it,
      not only from a trailing "/".
- [x] **Capabilities in --version** (p3) [feature] (done 2026-11-10 18:05): fzx probes each prettypath binary (by path and mtime)
      to learn whether "%" and paths directly under "/" survive; a version number callers can compare (or a
      `--features` line) would replace the probe.
- [x] **256-color output** (p3) [feature] (done 2026-11-10 18:05): `force_256` in opts.lua is unused, so 256-color terminals get
      24-bit escapes. Add `--color=256`: icons use their `cterm_color`, the hex colors in opts.colors map to
      the nearest xterm-256 index (computed once per color, like the truecolor cache in color.lua).
- [x] **Unknown options are ignored** (p3) [bug] (done 2026-11-10 18:00): `--colr=never` or `--feild=2` is silently dropped by
      opts.apply_args. Reject any `--name` not in prettypath/cli.lua's option table, exit 2, as bad values do.
- [x] **zsh and fish completions are only syntax-checked** (p3) [test] (done 2026-11-10 18:19): specs run `zsh -n` and drive the bash
      completion function; zsh's `_arguments` behavior is untested and fish is not installed here. Add a
      zpty-driven zsh check and a `fish --no-execute` one where fish exists.

### 3. Correctness and packaging (completed 2026-11-10)

- [x] **Library use parses the host's arg** (p2) [bug] (done 2026-11-10 17:25): `require("prettypath")` from other Lua code (an
      nvim plugin) reads the host program's `arg` as prettypath options. Parse arguments only in
      bin/prettypath.lua.
- [x] **pretty_dir and pretty_file return nothing** (p2) [bug] (done 2026-11-10 17:25): both call `pretty_path` without `return`.
- [x] **Rockspec misses modules** (p2) [bug] (done 2026-11-10 17:25): override_materialicons and override_webicons are not listed,
      so a luarocks install lacks them.
- [x] **cli_spec expects dev-3** (p3) [test] (done 2026-11-10 17:25): the version test still checks the old rockspec version.
- [x] **Unassigned icons report** (p3) [chore] (done 2026-11-10 18:19): run --output_stats over a large real listing (~/ghq, ~/.config)
      and add icons for the most common unassigned names and extensions.
- [x] **bin loads a second copy of each module** (p2) [bug] (done 2026-11-10 17:25): bin/prettypath.lua requires `"../prettypath"`,
      `"../prettypath/opts"` and `"../prettypath/utils"`; Lua caches those under different names than the
      `prettypath.opts` / `prettypath.utils` the library uses, so bin and library each have their own opts
      table and format cache. Harmless while both parse `arg`, but it breaks the moment only bin parses it.
      Require `prettypath.*` and put the script's parent directory on package.path (from arg[0]).
- [x] **Metadata tokens on missing or unstatted files** (p2) [bug] (done 2026-11-10 17:44): `%size%` on a missing file raises in
      lua-filesize, so the whole line passes through unformatted; `%mod%` on a missing file prints the
      current time (os.date(nil)); `%mod_ago%` with stat off prints "57y ago" (epoch). Print "" (or "-")
      when the field is nil, in prettypath/format.lua.
- [x] **--output_stats on empty input prints nan** (p3) [bug] (done 2026-11-10 18:00): Percentage and Average divide by
      stats.total = 0; elapsed time comes from os.time() (1s resolution), so Average is 0 on most runs.
      Guard the zero case and time with os.clock() or uv.hrtime(). Stats also go to stdout, mixed into the
      data; stderr would keep pipelines clean.
- [x] **Name colors ignore missing** (p3) [bug] (done 2026-11-10 18:00): color.lua's color_name returns the name uncolored when
      `color_name ~= false`, before the missing check, and carries a TODO about a 1-100 scale that
      opts.lua documents but nothing implements (default_opts.color_name = 0 is overridden by false).
      Decide what color_name means and drop the dead branch.
- [x] **Custom icons in override.lua are overwritten** (p3) [bug] (done 2026-11-10 18:19): the hand-picked entries at the top of
      override.lua's icons table (mp3, wav, `Gemfile$`, zip, tar) are defined again further down the same
      table literal, and the later entry wins (luacheck W314), so the custom icons and colors never apply.
      Keep one entry per key: move the custom ones after the generated block, or into their own table merged last.
- [x] **make format rewrites the icon data files** (p3) [chore] (done 2026-11-10 18:23): `make format` (stylua on prettypath/*.lua)
      reformats iconmap.lua, override*.lua, nonicons.lua and inspect.lua, thousands of lines of generated or
      vendored data. Add a .styluaignore for them (or narrow the Makefile globs) so a format run touches code only.
- [x] **Icon data modules: dead code and missing returns** (p3) [chore] (done 2026-11-10 18:23): iconmap.lua exports
      `directory_icon`, which is never defined (nil); override_materialicons.lua and override_webicons.lua
      build their tables but return nothing, so `require` gives `true`; nonicons.lua has an unused
      generate_icons with unreachable code. Return the tables (or drop the modules) so luacheck is clean.
      Also override.lua's `Gemfile$` keys (custom and generated): icon lookup is by exact name, so a key
      with a literal "$" never matches `Gemfile`.

### 4. Tooling and docs (completed 2026-11-10)

- [x] **Tests need luarocks paths in the environment** (p3) [test] (done 2026-11-10 18:19): `make test` fails with "module 'luv'
      not found" unless the shell has `eval "$(luarocks --local path)"`; busted and the CLI specs run plain
      `lua`. Have the Makefile test targets set LUA_PATH/LUA_CPATH from `luarocks path`.
- [x] **Makefile is mostly dead lunamark targets** (p3) [chore] (done 2026-11-10 18:23): ROCKSPEC/rockspec.in/REVISION, bench (Markdown
      test files that do not exist), prof, coverage (bin/shtest), docs, website, standalone and the
      install target do not apply to this project. Remove them; the Benchmark target item replaces bench.
- [x] **install.sh is stale** (p3) [chore] (done 2026-11-10 18:23): it builds prettypath-dev-2.rockspec and reads files.txt,
      both gone. Update it to the current rockspec or delete it in favor of `make rock`.
- [x] **Rockspec installs scripts as modules** (p3) [chore] (done 2026-11-10 18:23): build.install.lua maps `bin.prettypath` and
      `bin.prettypath_test` as Lua modules, and installs prettypath_test as a user-facing binary.
- [x] **No README** (p3) [docs] (done 2026-11-10 18:23): the only usage docs are CLAUDE.md and --help; the rockspec homepage points
      at a repo with no README. Add one with install, options, tokens and icon overrides.
- [x] **No LICENSE file** (p3) [docs] (done 2026-11-10 18:57): the rockspec and README say MIT, but the repo has no LICENSE, which
      the MIT terms expect alongside the code. Add one with the copyright holder and year.

### 5. Follow-ups (completed 2026-11-10)

- [x] **$HOME itself is not shown as ~** (p3) [bug] (done 2026-11-10 19:25): `/home/me` (or `/home/me/`) prints `%dir%` "/home/" and
      `%name%` "me"; parse_path in prettypath.lua only replaces HOME as a prefix of the directory part, so
      the home directory itself (zoxide and fzx dirs list it) never becomes "~". Map a path equal to HOME
      to `%dir%` "" and `%name%` "~" (or the home_name option).
- [x] **An empty line gets an icon** (p3) [bug] (done 2026-11-10 19:25): an empty input line prints the default icon and an empty
      name instead of an empty line (`printf '\n' | prettypath` gives "<icon> "). Pass empty lines (and
      empty `--field` fields, `-0` records) through unchanged, as a line without the field already is.
- [x] **A score before a relative path is not read** (p3) [bug] (done 2026-11-10 19:25): "12 lib/x.lua" is taken as one path
      ("12 lib/x.lua", score 0); the score pattern in parse_path requires an absolute path after it. Accept
      any path after the number, or document %score% as absolute-only. With `--field`, the score column
      is not visible to %score% at all; a `--score_field=N` would cover ranked tabbed input.
- [x] **opts.colors.date and opts.colors.size are unused** (p3) [refactor] (done 2026-11-10 19:36): opts.lua defines colors for the
      date and size tokens, but format.lua prints them plain. Color them (through color.lua, so
      --color=never and 256 apply) or drop the two options.
- [x] **filetype-generator.sh fetches from the old devicons URL** (p3) [chore] (done 2026-11-10 19:52): bin/filetype-generator.sh
      curled one file of the old kyazdani42/nvim-web-devicons, which now keeps its tables in several modules,
      and ran /usr/bin/nvim. Updated 2026-11-10: it clones nvim-tree/nvim-web-devicons (DEVICONS_REPO), reads
      the icon names in a headless nvim (NVIM) and fetches 732 names. Left: a full run (one nvim per name,
      a few minutes) to compare its filetypes table with iconmap.lua's before the next icon refresh. Done
      2026-11-10: the full run works (170 filetypes; detection now `-u NONE` + `filetype on`, since
      `-u NORC` ran ftplugins and the user's after/ftplugin); the comparison is the next item.
- [x] **iconmap.lua's filetypes table is stale and partly wrong** (p3) [bug] (done 2026-11-10 19:58): it backs only the library's
      `devicons.get_by_filetype(ft)` (the CLI never reads it). Against bin/filetype-generator.sh's output
      (2026-11-10, current nvim-web-devicons): 85 of its 160 entries agree, 2 map to the wrong icon (`fortran`
      to "f#", the F# icon; `cobol` to a name the generator lists as cbl/cob/cpy), 73 keys are not vim
      filetypes at all (`Brewfile`, `png`, `jpg`, `LICENSE`, `Gemfile` -> "Gemfile$", ...), and 83 current
      filetypes are missing (`gitignore`, `jsonc`, `terraform-vars`, `typst`, `just`, `po`, ...). Rebuild it
      from the generator (one icon name per filetype: the first that has an icon), and update the
      iconmap and devicons specs that pin today's entries.
- [x] **CLI specs only run under lua 5.1** (p3) [test] (done 2026-11-10 19:36): the specs that spawn the CLI call `lua
      bin/prettypath.lua`, so `busted --lua=luajit` runs only the library specs under luajit, while the
      installed launcher runs the CLI under luajit. Take the interpreter from an env var (LUA, as bench.sh
      does) and add `make test-luajit`.
- [x] **No CI** (p3) [chore] (done 2026-11-10 19:43): nothing runs `make check test` on a push. A GitHub Actions workflow with lua 5.1
      and luajit (luarocks install luv lua-filesize busted luacheck, stylua from its release) would catch a
      broken push the way the local suite does.
- [x] **Time format is fixed** (p3) [feature] (done 2026-11-10 19:36): `%mod%` and friends print `os.date("%x %X")`, locale-dependent
      and not configurable. A `--time_format=STRFTIME` option (default unchanged) would let callers line
      up columns or use ISO dates.
- [x] **Broken symlinks look like missing files** (p3) [feature] (done 2026-11-10 19:36): with a stat, a symlink whose target is gone
      fails fs_stat and is dimmed as missing, same as a path that does not exist. fs_lstat on failure would
      tell them apart (a broken-link icon or color), for listings like `find -L`.

### 6. Release health (completed 2026-12-10)

- [x] **--version still says 0.8.1, and CI is red** (p1) [bug] (added 2026-12-10) (done 2026-12-10 16:21) the 0.9.0 release never bumped `VERSION`.
      `bin/prettypath.lua:3` is the version's only home; the tag, CHANGELOG and Justfile commit went out
      without it. spec/records_spec.lua:124 (newest CHANGELOG version == `--version`) fails, the only failure
      in the suite, and every CI run since v0.9.0 has failed. Callers compare `--version`, so it matters
      outside the specs too. Fix: bump it in the next release (0.9.1), and run `make test` before tagging.
- [x] **install-check passes on an outdated install** (p2) [bug] (added 2026-12-10) (done 2026-12-10 16:25) it checks that a launcher and a rock exist, not which.
      Justfile's recipe is what `deploy --with repos` uses to decide on a reinstall, so a host with any older
      prettypath never gets the new one. Compare the installed `prettypath --version` with the checkout's
      (needs the item above first), which also catches a launcher that no longer runs.
- [x] **Launcher misses a LuaJIT installed as `lua`** (p3) [perf] (added 2026-12-10) (done 2026-12-10 16:25) it only looks for a command named `luajit`.
      On this machine `lua` (~/.local/bin/lua) is LuaJIT 2.1 and there is no `luajit`, so the installed
      prettypath runs under lua5.1 at about half the speed. Have scripts/install-launcher.sh probe `lua`
      for the `jit` global at install time. `make test` also runs whichever `lua` comes first on PATH.
- [x] **just has no lint recipe, and test skips test-progress** (p3) [chore] (added 2026-12-10) (done 2026-12-10 16:25) `just test` is a plain `make test`.
      Add `just lint` (`make check`) and run tests through `test-progress run --`.

### 7. Bugs (completed 2026-12-10)

- [x] **Relative times are ambiguous and drop the 1** (p2) [bug] (added 2026-12-10) (done 2026-12-10 16:21) `3m ago` is both 3 minutes and 3 months.
      prettypath/format.lua's `short` and `minimal` tables use "m" for minute and month, and the short
      singulars have no number: a 60-second-old file prints `m ago`, an hour `h ago` (checked). Use `mo` for
      months and `1m ago` / `1h ago`. A time in the future prints `now`; decide whether that is wanted.
      The specs cannot catch it: format_spec accepts `match("10") or match("m")`. Assert exact strings.
- [x] **--output_stats counts are wrong with missing files** (p2) [bug] (added 2026-12-10) (done 2026-12-10 16:21) the percentage can go negative (-200% seen).
      prettypath.lua:121-144 adds to `stats.total` only when the stat succeeds, but `unassigned` includes
      missing paths: 3 missing and 1 found printed Total 1, Percentage -200%, and an Average 4x too high.
      Count every path in total.
- [x] **%create% is the change time, documented as creation** (p2) [bug] (added 2026-12-10) (done 2026-12-10 16:23) `--help` says "Creation time", README "change".
      utils.file_stat reads `stat.ctime`, which a chmod or rename updates. luv's fs_stat also returns
      `birthtime`: use it (falling back to ctime where the filesystem has none), or fix the help text.
- [x] **Icon lookup is case-sensitive** (p2) [bug] (added 2026-12-10) (done 2026-12-10 16:23) `x.JPG` and `notes.MD` get the default icon.
      devicons.match_icon tries the exact name and extension only, so camera and Windows files miss. Fall
      back to the lowercased name, then extension; exact entries (`R`, `Makefile`) must still win.
- [x] **Write errors exit 0** (p3) [bug] (added 2026-12-10) (done 2026-12-10 16:23) `prettypath > /dev/full` loses all its output and reports success.
      bin/prettypath.lua treats any failed `io.write` as a closed pipe, and nothing checks the final flush.
      Flush at the end and exit 1 with a message on any error but EPIPE.
- [x] **--base takes only the literal prefix** (p3) [bug] (added 2026-12-10) (done 2026-12-10 16:23) `--base=./src` and `--base=.` match nothing.
      parse_path strips `./` from the path but base_dir does not strip it from the base; and a relative base
      never matches absolute paths. Normalize `./`, and resolve a relative base against the working directory.
- [x] **A HOME with a trailing slash breaks ~** (p3) [bug] (added 2026-12-10) (done 2026-12-10 16:23) `HOME=/home/me/` shows full paths in %dir%.
      prettypath.lua:24 uses $HOME as is and then appends "/". Strip trailing slashes once, on load.
- [x] **A table --time_format prints a table address** (p3) [bug] (added 2026-12-10) (done 2026-12-10 16:23) `--time_format='*t'` (or `!*t`) makes os.date return a table.
      The check in opts.lua:166 only tests that os.date does not raise. Also require a string result.
- [x] **Unreadable symlink targets show as broken** (p3) [bug] (added 2026-12-10) (done 2026-12-10 16:23) a link to a path that gives EACCES gets the broken-link icon.
      utils.file_stat takes any fs_stat failure on a link as a missing target. Check for ENOENT (and ELOOP).
- [x] **icon-report fails on relative directories** (p3) [bug] (added 2026-12-10) (done 2026-12-10 16:23) `make icon-report DIRS=spec` exits 1.
      The `grep '^/\|^\.'` keeps only paths starting with "/" or ".", so `DIRS=src` finds none, and grep's
      status ends the script (pipefail); so does a listing with nothing unassigned.

### 8. Features (completed 2026-12-10)

- [x] **Colors from the command line or environment** (p2) [feature] (added 2026-12-10) (done 2026-12-10 16:27) opts.colors can only be changed by editing opts.lua.
      The defaults are dark blues (`#334455` for missing is hard to read on a dark background, unreadable on
      some themes). Add `--colors=name:#4489bb,dir:#556789,...` (fzf's syntax), and perhaps PRETTYPATH_OPTS.
- [x] **Icons for special directories** (p2) [feature] (added 2026-12-10) (done 2026-12-10 16:27) every directory gets the same folder icon.
      match_icon never looks at a directory's name, though iconmap has entries such as `node_modules`. Add a
      directory table (.git, node_modules, src, test, docs, .config, Downloads, ...) consulted before "/".
- [x] **Escape control characters in names** (p3) [feature] (added 2026-12-10) (done 2026-12-10 16:27) a filename with ESC in it is printed raw.
      Such a name can recolor or drive the terminal, and a CR from a CRLF list gives the default icon. Show
      control characters as `?` (as ls does) in %name% and %dir%, keep %path% exact; drop a trailing CR.
- [x] **Icons for common unassigned types** (p3) [feature] (added 2026-12-10) (done 2026-12-10 16:27) `make icon-report` over ~/ghq/.../njhoffman: 88% assigned.
      9195 of 80709 files had none: Python packaging (WHEEL, RECORD, METADATA, .pyx, .pxd, .whl), Fortran
      (.f90, .f), .npy, .mat, .vcxproj; also Justfile, not in the table at all. Add aliases in override.lua.
- [x] **Column width in tokens** (p3) [feature] (added 2026-12-10) (done 2026-12-10 16:27) sizes and dates do not line up.
      `%size:8%` (right-aligned; negative for left) would pad by display width before coloring, so metadata
      lists read as columns without an awk or `column` step that miscounts the escapes.
- [x] **More tokens** (p3) [feature] (added 2026-12-10) (done 2026-12-10 16:27) `%ext%`, `%stem%`, `%mode%` (rwx), `%owner%` and `%target%` (a symlink's).
      The stat already holds mode and uid. Dirs could also print `-` for %size%, not the inode's.

### 9. Cleanup and docs (completed 2026-12-10)

- [x] **Personal files in the public repo** (p2) [chore] (added 2026-12-10) (done 2026-12-10 16:29) `.claude/settings.local.json` and tests/*.txt are tracked.
      The settings file is per-machine by design: `git rm --cached` it and add it to .gitignore.
      tests/{all,file,dir}*.txt list real paths under my home, read only by tests/run.sh (a manual fzf demo
      that works only from inside tests/). Replace with made-up paths under a demo/ or delete both.
- [x] **Unused icon sets and dead code** (p3) [refactor] (added 2026-12-10) (done 2026-12-10 16:29) about 4,700 lines are installed and never loaded.
      override_materialicons, override_nonicons, override_webicons and nonicons; icons/vscode.csv has no
      reader. Either add an `--icons=SET` option or delete them. Also: `pathinfo.stat_type`, `format.nop`
      (only its spec uses it), time_ago's unreachable `lang_format`, and iconmap's `Gemfile$` and
      `Vagrantfile$` keys, which an exact-name lookup never matches.
- [x] **Rockspec is a dev one only** (p3) [chore] (added 2026-12-10) (done 2026-12-10 16:29) no versioned rockspec, and no `lua` constraint.
      `prettypath-dev-4` gives `luarocks show` no link to the release version. Add `lua >= 5.1, < 5.2` (what
      is tested) and generate a tagged `prettypath-X.Y.Z-1.rockspec` at release, or publish to luarocks.org.
- [x] **CI does not cover the installer** (p3) [test] (added 2026-12-10) (done 2026-12-10 16:29) nothing runs `make install` and the installed command.
      The launcher spec uses fake paths. A CI step: `make install`, `prettypath --version`, one path through.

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
