# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

prettypath is a Lua CLI tool that decorates file paths with devicons (Nerd Font icons) and ANSI colors. It reads file paths from stdin and outputs formatted paths with icons, colors, and optional file metadata (size, timestamps).

## Build & Install

```bash
# Install (recommended): luarocks --local make, then scripts/install-launcher.sh writes a launcher over the
# luarocks wrapper: luajit when installed (else lua5.1), module paths set directly, no luarocks.loader.
# PRETTYPATH_LUA=interpreter overrides at run time; LUAROCKS="luarocks" installs system-wide.
make install

# Plain luarocks install (keeps the luarocks wrapper: lua5.1, slower startup)
luarocks --local make prettypath-dev-4.rockspec
```

## Linting & Formatting

```bash
# Run luacheck linter
make lint

# Format code with stylua
make format

# Check formatting without modifying
make format-check
```

Configuration files:
- `.luacheckrc` - Luacheck linter settings
- `stylua.toml` - StyLua formatter settings
- `.editorconfig` - Editor configuration

## Running

```bash
# Basic usage - pipe paths through prettypath
find . -type f | prettypath

# With custom format
echo "/path/to/file.lua" | ./bin/prettypath.lua --format='%path% %icon% %dir%%name%'

# With stats output
fd . | ./bin/prettypath.lua --output_stats=true

# Test different formatters
echo "/path/to/file.lua" | ./bin/prettypath_test.lua
```

## Architecture

### Entry Points
- `bin/prettypath.lua` - Main CLI script, reads stdin line by line
- `bin/prettypath_test.lua` - Test script that runs multiple format patterns

### Core Module (`prettypath.lua`)
Main API returning `pretty_path(path, user_opts, path_type)`. Parses paths, optionally stats files via luv, retrieves icons from devicons module.

### Module Structure (`prettypath/`)
- `opts.lua` - Configuration options; `opts.apply_args(argv)` applies CLI args (only bin calls it, so a library
  `require` never reads the host's `arg`)
- `switches.lua` - The switches: name, value, default and help text; the only part of the CLI spec a normal run loads
- `cli.lua` - The CLI spec (help-format v1), loaded only for commands, `--help` and `--version`: `switches.lua`, commands, format tokens and help topics, which `--help`,
  `prettypath help TOPIC`, `prettypath manpage`, `prettypath completion bash|zsh|fish` and README.md's usage
  block (`make readme`) are all generated from; spec/help_spec.lua checks them (add a new option in
  `switches.lua` and `opts.apply_args`)
- `devicons.lua` - Icon lookup by filename/extension, wraps iconmap
- `iconmap.lua` - Base icon definitions (icon char, color, name) keyed by filename/extension
- `override.lua` - Custom icon overrides merged into iconmap (primary customization point)
- `color.lua` - ANSI color output using 24-bit truecolor (`\27[38;2;R;G;B;m`)
- `format.lua` - Time/size formatting
- `utils.lua` - Format string parsing, file stat via luv, deep table extend

### Format Tokens
Used in `--format=` option:
- `%path%` - Original path
- `%icon%` - Devicon with color
- `%dir%` - Directory portion (colorized)
- `%name%` - Filename portion (colorized)
- `%ext%`, `%stem%` - Extension, and filename without it
- `%score%` - Optional numeric score (for ranked results)
- `%size%`, `%access%`, `%mod%`, `%create%` - File metadata
- `%mode%`, `%owner%`, `%target%` - Permissions, owner, symlink target
- `%size:8%`, `%name:-30%` - Any token padded to columns (right-, left-aligned)
- `%access_ago%`, `%mod_ago%`, `%create_ago%` - Relative timestamps

### Icon Customization
To add/override icons, edit `prettypath/override.lua`: hand-picked entries go in its `custom` table (applied
after the generated `icons`, so they win), and a type that should reuse an existing icon goes in `aliases`
(`['ext'] = 'donor-key'`), and a directory's folder glyph in `directories`. spec/override_spec.lua fails on a repeated key. Icon entries:
```lua
['extension'] = {
  icon = '',      -- Nerd Font glyph
  color = '#hex',   -- Hex color for truecolor terminals
  cterm_color = '0', -- 256-color fallback
  name = 'Name',
}
```

## Testing

Tests use busted framework. Test files are in `spec/` directory.

```bash
# Run all tests (make test-luajit: the same under luajit, the CLI included)
make test

# Run tests with verbose output
make test-verbose

# Run unit tests only (exclude integration)
make test-unit

# Run tests in watch mode
make test-watch

# Run with coverage
make test-coverage

# Run busted directly
busted

# Run specific test file
busted spec/devicons_spec.lua
```

## Dependencies
- `luv` (libuv bindings) - File stat operations
- `busted` (test only) - Testing framework

## fzx

`docs/contract.md` is what fzx relies on (spec/contract_spec.lua checks it). Changing any of it needs a change there.
The version is `VERSION` in bin/prettypath.lua; a release bumps it and CHANGELOG.md together (a spec compares them).
