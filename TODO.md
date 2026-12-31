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
