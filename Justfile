# prettypath: install is the Makefile's (luarocks --local rock plus its launcher).

# test-progress (~/.shell) shows a run live and keeps it (~/.local/state/test-progress); without it, plain
# make. TEST_PROGRESS_MODE=pane|events|bar|plain picks its view
tp := if path_exists(home_directory() / ".shell/scripts/test-progress") == "true" { home_directory() / ".shell/scripts/test-progress" } else { "" }

# list recipes
default:
    @just --list

# make install: `luarocks --local make` of the dev rockspec, then the launcher in luarocks' bin dir (~/.luarocks/bin/prettypath)
install:
    #!/usr/bin/env bash
    set -euo pipefail
    command -v luarocks >/dev/null || { echo "install: luarocks not found (~/.shell's deploy installs it)" >&2; exit 1; }
    make install

# exit 1 unless the installed prettypath runs and is this checkout's version (deploy reinstalls then)
install-check:
    #!/usr/bin/env bash
    set -euo pipefail
    bin="${PRETTYPATH_BIN:-$(luarocks --local config deploy_bin_dir)/prettypath}"
    want="$(sed -n 's/^local VERSION = "\(.*\)"$/prettypath \1/p' bin/prettypath.lua)"
    got="$("$bin" --version 2>/dev/null </dev/null || true)"
    [[ -n $want && $got == "$want" ]] || { echo "install-check: installed: ${got:-none that runs}; checkout: $want" >&2; exit 1; }

# the test suite (make test), through test-progress when it is installed
test:
    {{ if tp == "" { "make test" } else { tp + " run --kind tap -- make -s test BUSTED_ARGS='-o TAP'" } }}

# luacheck and the stylua format check (make check), through test-progress when it is installed
lint:
    {{ if tp == "" { "make check" } else { tp + " lint -- make check" } }}
