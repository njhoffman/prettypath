LUAROCKS ?= luarocks --local
DEV_ROCKSPEC = prettypath-dev-4.rockspec
LUA_SOURCES = bin/*.lua prettypath.lua prettypath/*.lua scripts/*.lua spec/*.lua

.PHONY: all install install-docs readme rock lint check format format-check test test-luajit test-unit test-watch test-verbose test-coverage \
	bench icon-report sync-icons demo rockspec clean

all: lint test

# luarocks install, then the launcher over its wrapper (luajit when installed, no luarocks.loader at startup) and
# the modules precompiled in the rock's directory, which luarocks removes with the rock;
# LUAROCKS="luarocks" for a system-wide tree
install:
	$(LUAROCKS) make $(DEV_ROCKSPEC)
	bash scripts/install-launcher.sh \
		"$$($(LUAROCKS) config deploy_bin_dir)/prettypath" \
		"$$($(LUAROCKS) config deploy_lua_dir)" \
		"$$($(LUAROCKS) config deploy_lib_dir)" \
		"$$($(LUAROCKS) show --rock-dir prettypath)/bin/prettypath" \
		"$$($(LUAROCKS) config variables.LUA)" \
		"$$($(LUAROCKS) show --rock-dir prettypath)/bytecode"
	$(MAKE) --no-print-directory install-docs

# the man page and the zsh, bash and fish completions, from the installed prettypath (prettypath/cli.lua's spec)
DATA_HOME ?= $(or $(XDG_DATA_HOME),$(HOME)/.local/share)
MAN_DIR ?= $(DATA_HOME)/man/man1
ZSH_COMPLETION_DIR ?= $(DATA_HOME)/zsh/site-functions
BASH_COMPLETION_DIR ?= $(DATA_HOME)/bash-completion/completions
FISH_COMPLETION_DIR ?= $(DATA_HOME)/fish/vendor_completions.d
install-docs:
	bin="$$($(LUAROCKS) config deploy_bin_dir)/prettypath" && \
		mkdir -p "$(MAN_DIR)" "$(ZSH_COMPLETION_DIR)" "$(BASH_COMPLETION_DIR)" "$(FISH_COMPLETION_DIR)" && \
		"$$bin" manpage > "$(MAN_DIR)/prettypath.1" && \
		"$$bin" completion zsh > "$(ZSH_COMPLETION_DIR)/_prettypath" && \
		"$$bin" completion bash > "$(BASH_COMPLETION_DIR)/prettypath" && \
		"$$bin" completion fish > "$(FISH_COMPLETION_DIR)/prettypath.fish"

# README.md's usage block: the help at 100 columns, without colors (spec/readme_spec.lua compares them)
readme:
	lua scripts/readme-usage.lua

# plain luarocks install: keeps the luarocks wrapper (lua5.1, slower startup)
rock:
	$(LUAROCKS) make $(DEV_ROCKSPEC)

# the release rockspec, build/prettypath-X.Y.Z-1.rockspec: the dev one with the version and its git tag
VERSION = $(shell sed -n 's/^local VERSION = "\(.*\)"$$/\1/p' bin/prettypath.lua)
rockspec:
	mkdir -p build
	sed -e 's/^version = .*/version = "$(VERSION)-1"/' \
		-e 's|^\( *\t*\)-- `make rockspec`.*|\1tag = "v$(VERSION)",|' \
		$(DEV_ROCKSPEC) > build/prettypath-$(VERSION)-1.rockspec

# Linting and formatting (.styluaignore keeps the generated icon data out of format runs)
lint:
	luacheck $(LUA_SOURCES)

check: lint format-check

format:
	stylua --respect-ignores $(LUA_SOURCES)

format-check:
	stylua --respect-ignores --check $(LUA_SOURCES)

# Testing. The specs (and the CLI they run) load luv from the user's luarocks tree:
# put its paths in the environment first, so a plain shell needs no `eval "$(luarocks path)"`.
LUAROCKS_ENV = eval "$$($(LUAROCKS) path 2> /dev/null)" && export LUA_PATH LUA_CPATH &&

test:
	$(LUAROCKS_ENV) busted $(BUSTED_ARGS)

test-unit:
	$(LUAROCKS_ENV) busted --exclude-tags=integration

test-watch:
	$(LUAROCKS_ENV) busted --watch

test-verbose:
	$(LUAROCKS_ENV) busted --verbose

# the whole suite under luajit: the library specs (busted --lua) and the CLI they start (LUA, read by the
# specs that run bin/prettypath.lua), as the make install launcher runs it
test-luajit:
	$(LUAROCKS_ENV) LUA=luajit busted --lua=luajit

test-coverage:
	$(LUAROCKS_ENV) busted --coverage && luacov

# startup and µs per path over a fixed generated list; LUA=luajit, PATHS=N, RUNS=N
bench:
	LUA="$(or $(LUA),lua)" bash bench/bench.sh

# icon coverage over real listings and the most common types without an icon; DIRS="~/ghq ~/.config", TOP=40
icon-report:
	$(LUAROCKS_ENV) bash scripts/icon-report.sh $(or $(DIRS),.)

# prettypath/webicons.lua from the current nvim-web-devicons: what our own tables lack. VERBOSE=1 lists the
# entries of ours whose glyph differs from upstream's
DEVICONS_REPO ?= https://github.com/nvim-tree/nvim-web-devicons
sync-icons:
	tmp="$$(mktemp -d)" && trap 'rm -rf -- "$$tmp"' EXIT && \
		git clone --quiet --depth 1 "$(DEVICONS_REPO)" "$$tmp/devicons" && \
		$(LUAROCKS_ENV) lua scripts/sync-devicons.lua "$$tmp/devicons"

# the paths on stdin with every format token (README.md and bin/ from a terminal)
demo:
	$(LUAROCKS_ENV) if [ -t 0 ]; then printf 'README.md\nbin/\n' | lua scripts/demo.lua; else lua scripts/demo.lua; fi

clean:
	-rm -f luacov.stats.out luacov.report.out
	-rm -rf build
