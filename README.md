# prettypath

Decorate file paths with [Nerd Font](https://www.nerdfonts.com/) icons and colors. prettypath reads paths on stdin
and prints each one through a format, so a file list from `fd`, `find` or `git ls-files` comes out with an icon,
a dimmed directory and a colored name, ready for `fzf --ansi`.

```sh
fd . | prettypath --format='%icon% %dir%%name%'
fd . "$PWD" | prettypath --base="$PWD" --format=$'%path%\t%icon% %dir%%name%' |
  fzf --ansi --delimiter='\t' --with-nth=2 --accept-nth=1
```

Each input line gives exactly one output line (or record, with `-0`); a line that cannot be formatted is
printed unchanged, so output can always be paired with input.

## Install

Requires Lua 5.1 or LuaJIT, [luarocks](https://luarocks.org/), and a Nerd Font in the terminal.

```sh
make install
```

`make install` runs `luarocks --local make` (installing the `luv` dependency) and then
puts a small launcher in place of the luarocks wrapper: it runs prettypath under `luajit` when that is
installed (about twice as fast per path) and `lua5.1` otherwise, and skips `luarocks.loader` at startup.
It also precompiles the modules for both, which takes about a third off each start; after installing or upgrading
LuaJIT, run it again (until then the sources are used).
`PRETTYPATH_LUA=/path/to/lua` picks the interpreter at run time; `LUAROCKS=luarocks make install` installs
into the system tree. A plain `luarocks --local make prettypath-dev-4.rockspec` also works and keeps the
luarocks wrapper.

## Usage

<!-- usage: make readme writes this block from prettypath/cli.lua -->

```
prettypath - Decorate file paths with devicons and colors

Usage:
  prettypath [switches]
  prettypath COMMAND [ARGUMENT]

Description:
  prettypath reads paths on stdin, one per line (NUL-separated with -0), and prints each through the
  format: an icon, a dimmed directory and a colored name, ready for fzf --ansi. Each input line
  gives exactly one output line; a line that cannot be formatted is printed unchanged. Paths go on
  stdin, never on the command line.

  --version prints prettypath X.Y.Z (semantic versioning); callers compare it to check for a
  feature. A bad switch or value exits 2 before any input is read.

Commands:
  completion  Print the zsh, bash or fish completion script
  manpage     Print the man page (roff)
  help        Show the help of a command, a format token or a topic

Format tokens:
  %path%        The path as given, a trailing / removed
  %icon%        The file type's icon, colored, with its trailing space
  %dir%         The directory part, colored; ~ under $HOME, relative under --base
  %name%        The file name, colored
  %ext%         The file name's extension, empty for dotfiles and directories
  %stem%        The file name without its extension
  %score%       A number read from the start of the line, for ranked lists
  %size%        The file size, human-readable; - for a directory
  %mode%        Type and permissions, as ls -l shows them
  %owner%       The owner's user name
  %target%      A symlink's target; empty for other files
  %access%      The last access time (--time_format)
  %mod%         The last modification time (--time_format)
  %create%      The creation time (--time_format)
  %access_ago%  The last access, relative (3h ago)
  %mod_ago%     The last modification, relative (3h ago)
  %create_ago%  The creation time, relative (3h ago)
  A width pads a token: %size:8% at the right, %name:-30% at the left; %name:-30.30% also cuts it.
  The tokens from %size% on stat each file. prettypath help %TOKEN% for one, prettypath help format
  for the rest.

Switches:
  -h, --help            Show this help, or a command's with prettypath COMMAND --help
  -v, --version         Print prettypath X.Y.Z and exit
  --format=FORMAT       The output format: tokens such as %icon% and %name% in any text (prettypath
                        help format) (default: %path% %icon% %dir%%name%)
  --stat_file=MODE      Stat each file: auto only when the format has a size, mode, owner, target or
                        time token; true always, which also dims missing files and gives directories
                        the folder icon without a trailing / (auto, true, false; default: auto)
  --output_stats=BOOL   Print counts of missing paths and paths without an icon, and the time per
                        path, to stderr when done; bare, it means true (true, false; default: false)
  --base=DIR            Show directories under DIR relative to it in %dir% (%path% stays as given);
                        a relative DIR is taken from the working directory
  --dirs                Treat every path as a directory, for lists without a trailing / (zoxide's)
  --field=N             Decorate only field N of each line (1 is the first, -1 the last) and pass
                        the other fields through; a line without field N is printed unchanged
  --delimiter=D         The field separator for --field, taken literally; \t as typed is a tab
                        (default: tab)
  --line-buffered       Flush after every record; without it, the rows of what has been read so far
                        go out together
  --time_format=FORMAT  The strftime format of %access%, %mod% and %create%; %F %R gives 2026-11-10
                        17:45 (default: %x %X, the locale's date and time)
  -0, --null            Records are separated by NUL, in and out (fd -0, find -print0, fzf --read0),
                        for names with newlines
  --color=MODE          Color the output: always, never, auto (only when stdout is a terminal) or
                        256 (xterm-256 colors for terminals without truecolor); icons are printed
                        either way (always, never, auto, 256; default: always, or never with
                        NO_COLOR)
  --colors=SPEC         Change colors: NAME:#RRGGBB or NAME:none, comma-separated
                        (name:#a9b665,dir:none), over $PRETTYPATH_COLORS; names: dir, name, icon,
                        folder, missing, score, date, size; name:ls takes the name's color from
                        LS_COLORS
  --theme=THEME         The terminal's background the colors are for; --colors wins over it (dark,
                        light; default: dark, or $PRETTYPATH_THEME)

Environment:
  NO_COLOR             No colors, unless --color says otherwise
  PRETTYPATH_COLORS    Colors, as --colors takes them; --colors wins over it
  PRETTYPATH_THEME     dark or light, as --theme takes it; --theme wins over it
  PRETTYPATH_LUA       The interpreter the make install launcher runs (default: luajit when
                       installed)
  HOME                 Paths under it show ~ in %dir%
  XDG_CONFIG_HOME      Where prettypath/icons is looked for (default: ~/.config)
  CLICOLOR_FORCE       Color the help when it goes into a pipe
  FZF_PREVIEW_COLUMNS  The help's width, then COLUMNS, then the terminal's (at most 100)

Files:
  ~/.config/prettypath/icons  Your own icons, one per line: KEY GLYPH [#RRGGBB] (prettypath help
                              icons)

Examples:
  prettypath --format='%icon% %dir%%name%' < <(fd --type f)
      The files under here with icons and colored names
  prettypath --format='%size:8% %mod_ago:8% %icon% %name%' < <(fd --type f)
      Sizes and ages in columns
  prettypath --dirs --format='%icon% %dir%%name%' < <(zoxide query -l)
      zoxide's directories, which have no trailing /
  prettypath --field=2 <<< $'12\t/etc/hosts'
      Decorate the path of a tabbed line, keeping its score
  prettypath --base="$PWD" --format='%icon% %dir%%name%' < <(fd . "$PWD")
      Absolute paths shown relative to the current directory

Run prettypath COMMAND --help, or prettypath help TOPIC, for details.
```

<!-- /usage -->

Flags can be given bare (`--dirs`) or with a value (`--dirs=false`), a switch that needs a value takes it after `=` or
as the next argument (`--color never`), and `-` and `_` are the same in option
names (`--stat-file`). An unknown option, a stray argument (paths go on stdin, not on the command line) or an
invalid value exits with status 2 and a message before any input is read.

### Format tokens

| Token | |
|---|---|
| `%path%` | The path as given (a trailing `/` removed) |
| `%icon%` | The icon, colored, with its trailing space |
| `%dir%` | The directory part, colored; under `$HOME` it starts with `~` (`$HOME` itself shows as `~`), under `--base` it is relative |
| `%name%` | The file name, colored |
| `%ext%`, `%stem%` | The file name's extension (`lua`) and the name without it; a dotfile or a directory has no extension |
| `%score%` | A score read from the start of the line, for ranked lists: before an absolute path always (`12.5 /path`), before a relative one when the format shows `%score%` (`3 src/a.lua`) |
| `%size%` | File size, human-readable, in `colors.size`; `-` for a directory |
| `%mode%` | Type and permissions as in `ls -l` (`-rw-r--r--`), in `colors.date` |
| `%owner%` | The owner's user name, in `colors.date` |
| `%target%` | A symlink's target; empty for other files |
| `%access%`, `%mod%`, `%create%` | Access, modification and creation times (`--time_format`), in `colors.date` |
| `%access_ago%`, `%mod_ago%`, `%create_ago%` | The same times, relative (`3h ago`) |

A token with a width is padded to that many columns, its text at the right (`%size:8%`) or the left
(`%name:-30%`); longer text is kept whole. A second number cuts it (`%name:-30.30%`, or `%dir:.40%` alone), with an
ellipsis at the end, or in the middle for `%path%`, `%dir%` and `%target%`.

Only `%name%`-shaped tokens are read; other text, `%` included, is printed as is. The tokens from
`%size%` on print a dimmed `-` for a missing file or with `--stat_file=false`. With a stat, a symlink whose target is
gone gets a broken-link icon. A trailing `/` marks a directory, and an empty line
stays empty. Control characters in names are shown as `?` in `%dir%` and `%name%` (`%path%` is exact), and the CR
of a CRLF list is dropped; use `-0` for names that end in one.

### Examples

```sh
# sizes and ages (these tokens make prettypath stat each file)
fd --type f . | prettypath --format='%size% %mod_ago% %icon% %dir%%name%'

# one field of tabbed input: scores stay in their column
printf '12\t/etc/hosts\n3\t/etc/passwd\n' | prettypath --field=2

# zoxide's directories, which have no trailing slash
zoxide query -l | prettypath --dirs

# names with newlines
fd -0 . | prettypath -0 --format='%icon% %name%' | fzf --read0 --ansi
```

## Shell completion and man page

`make install` writes the man page and the zsh, bash and fish completions under `~/.local/share` (`DATA_HOME=DIR`
to change it): `man/man1/prettypath.1`, `zsh/site-functions/_prettypath` and
`bash-completion/completions/prettypath`. By hand:

```sh
prettypath completion zsh > ~/.local/share/zsh/site-functions/_prettypath   # a directory in $fpath
prettypath completion bash > ~/.local/share/bash-completion/completions/prettypath
prettypath completion fish > ~/.config/fish/completions/prettypath.fish
prettypath manpage > ~/.local/share/man/man1/prettypath.1
```

The completions offer the commands, every switch with its description, the values of `--color`,
`--stat_file`, `--output_stats` and `--colors` (names, then `none`), format tokens after a `%` in `--format`,
and the topics of `prettypath help` (`format`, `color`, `colors`, `theme`, `icons`, `stat_file`, `output_stats` and every token,
`prettypath help %size%`), each with a one-line summary (bash shows the words alone); zsh puts each kind in a
group of its own.

## Icons

To change an icon for yourself, list it in `~/.config/prettypath/icons` (`$XDG_CONFIG_HOME` when set), one
`KEY GLYPH [#RRGGBB]` per line: an extension, a file name, or a directory name ending in `/`, in any case.

```
# extension, file name, directory
md M #a9b665
Makefile K
src/ S
```

A file gets the icon of its whole name, else of its longest known ending (`test.ts`, then `ts`), else of its name
before the first dot (`Dockerfile.dev`, `.env.local`), else of its ending without version numbers (`libx.so.6`).

The built-in icons come from `prettypath/iconmap.lua` with the overrides in `prettypath/override.lua` merged over it,
and `prettypath/webicons.lua` for what those two lack, generated from the current nvim-web-devicons by
`make sync-icons` (its notice is in [THIRD_PARTY.md](THIRD_PARTY.md)). To change or add one, edit `override.lua`:

- `custom`: hand-picked entries, applied last, so they win over any generated entry for the same key.
- `aliases`: a type that should reuse an existing icon, as `['ext'] = 'donor-key'` (`['o'] = 'bin'`).

```lua
['rockspec'] = { icon = '', color = '#f34436', cterm_color = '203', name = 'rockspec' },
```

Keys are extensions (`lua`) or whole file names (`Makefile`, `.gitignore`), tried as written and then in
lowercase. `directories` maps directory names to folder glyphs. `color` is used for truecolor
output and `cterm_color` for `--color=256`. `make icon-report DIRS="~/src ~/.config"` lists the most common
types under those directories that still have no icon.

## Library

```lua
local prettypath = require("prettypath")
prettypath.pretty_path("/etc/hosts", { format = "%icon% %name%" })  -- one path
prettypath.pretty_dir("/etc")                                       -- as a directory
prettypath.pretty_file("/etc")                                      -- as a file
prettypath.pretty_line("12\t/etc/hosts")                            -- honors opts.field
```

Options live in `require("prettypath.opts")` (a plain table: `opts.color = "never"`, `opts.base = "/src"`).
Loading the library never reads the host program's `arg`; `opts.apply_args(argv)` applies command-line style
options when wanted. One call can set `format`, `color`, `colors`, `base`, `home_name`, `time_format`, `stat_file`, `dirs`,
`color_icon`, `color_name`, `field` and `delimiter` for itself; any other name is an error.

## For callers

`prettypath --version` prints `prettypath X.Y.Z` (semantic versioning since 0.1.0). Compare it to check for a
feature; [CHANGELOG.md](CHANGELOG.md) lists what each version added. [docs/contract.md](docs/contract.md) is what
fzx relies on.

## Development

```sh
make test          # busted specs (loads the luarocks paths itself)
make test-luajit   # the same under luajit, the CLI included
make lint          # luacheck
make format        # stylua (the icon data files are in .styluaignore)
make bench         # startup and µs per path; LUA=luajit to compare
make rockspec      # build/prettypath-X.Y.Z-1.rockspec, for a release
make icon-report   # icon coverage over DIRS
make sync-icons    # webicons.lua from the current nvim-web-devicons
```

CI (.github/workflows/ci.yml) runs lint, the format check and the suite under lua 5.1 and luajit on every push.

## License

MIT, see [LICENSE](LICENSE).
