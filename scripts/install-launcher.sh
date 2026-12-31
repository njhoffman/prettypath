#!/usr/bin/env bash
# scripts/install-launcher.sh OUT LUA_DIR LIB_DIR SCRIPT FALLBACK_LUA [BYTECODE_DIR]
# Write the prettypath launcher to OUT (make install puts it over the luarocks wrapper). The launcher runs
# SCRIPT under luajit when it is installed (about 2x faster per path; a LuaJIT whose command is `lua`, found
# when this runs, counts), else FALLBACK_LUA, with LUA_DIR and
# LIB_DIR (the luarocks tree's modules) put first on the module paths. It skips the luarocks wrapper's
# luarocks.loader, which costs more than the rest of startup. PRETTYPATH_LUA=interpreter overrides the
# choice at run time.
# With BYTECODE_DIR, the script and its modules are precompiled there for each of these interpreters
# (scripts/compile.lua), and the launcher starts scripts/boot.lua, which runs them when they fit the interpreter
# and the sources when not. An interpreter that cannot compile them is a warning.
set -euo pipefail

if (($# < 5 || $# > 6)); then
  echo "usage: $0 OUT LUA_DIR LIB_DIR SCRIPT FALLBACK_LUA [BYTECODE_DIR]" >&2
  exit 2
fi
out="$1" lua_dir="$2" lib_dir="$3" script="$4" fallback="$5" bytecode="${6:-}"
here="$(dirname -- "${BASH_SOURCE[0]}")"

[[ -f "$script" ]] || { echo "install-launcher: no script at $script" >&2; exit 1; }

# single-quote a value for sh
q() {
  printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
}

# a LuaJIT installed as plain `lua`: used when there is no `luajit` command, if it loads the tree's luv
lua_jit=""
if found="$(command -v lua)" && [[ $found == /* ]] &&
  LUA_PATH="$lua_dir/?.lua;${LUA_PATH:-;}" LUA_CPATH="$lib_dir/?.so;${LUA_CPATH:-;}" \
    "$found" -e 'assert(jit) require("luv")' > /dev/null 2>&1; then
  lua_jit="$found"
fi

boot=""
if [[ -n $bytecode ]]; then
  rm -rf -- "$bytecode/by-interpreter"
  mkdir -p -- "$bytecode/by-interpreter"
  cp -- "$here/boot.lua" "$bytecode/boot.lua"
  boot="$bytecode/boot.lua"
  modules=(prettypath.lua)
  for file in "$lua_dir"/prettypath/*.lua; do modules+=("prettypath/${file##*/}"); done
  for lua in "$(command -v luajit || true)" "$lua_jit" "$fallback"; do
    [[ -n $lua ]] || continue
    "$lua" "$here/compile.lua" "$bytecode" "$script" "$lua_dir" "${modules[@]}" ||
      echo "install-launcher: not precompiled for $lua; it will run the sources" >&2
  done
fi

tmp="$(mktemp "${out}.XXXXXX")"
cat > "$tmp" << EOF
#!/bin/sh
# prettypath launcher, written by \`make install\` (scripts/install-launcher.sh); run it again after moving
# the luarocks tree. luajit when installed, else the interpreter luarocks uses; PRETTYPATH_LUA overrides.
lua_dir=$(q "$lua_dir")
lib_dir=$(q "$lib_dir")
boot=$(q "$boot")
script=$(q "$script")
lua_jit=$(q "$lua_jit")
if [ -n "\${PRETTYPATH_LUA:-}" ]; then
  lua=\$PRETTYPATH_LUA
elif command -v luajit > /dev/null 2>&1; then
  lua=luajit
elif [ -n "\$lua_jit" ] && [ -x "\$lua_jit" ]; then
  lua=\$lua_jit
else
  lua=$(q "$fallback")
fi
# ";;" (an unset path) stands for the interpreter's default path
LUA_PATH="\$lua_dir/?.lua;\$lua_dir/?/init.lua;\${LUA_PATH:-;}" \\
  LUA_CPATH="\$lib_dir/?.so;\${LUA_CPATH:-;}" \\
  exec "\$lua" \${boot:+"\$boot"} "\$script" "\$@"
EOF
chmod 755 "$tmp"
mv -f -- "$tmp" "$out"
