#!/usr/bin/env lua

local VERSION = "0.11.0"

-- Find the modules next to this script (a checkout: <root>/bin/prettypath.lua) before installed ones.
-- Requiring them as "prettypath.*" everywhere keeps one copy of each module: bin and the library share
-- the same opts table and format cache.
local script = (arg and arg[0]) or ""
local root = script:match("^(.*)/bin/[^/]+$") or (script:match("^bin/[^/]+$") and ".")
if root then
	package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. package.path
end

-- commands (completion, manpage, help), --help and --version run before the rest loads (prettypath.cli has no
-- dependencies)
local cli = require("prettypath.cli")
cli.version = VERSION
local code = cli.run(arg, io.stdout, io.stderr)
if code ~= nil then
	io.stdout:flush()
	os.exit(code)
end

-- a standard stream that is not open (`prettypath <&-`): luv would abort on it, so ask before loading it
-- (seek moves nothing here, and fails with another error on a pipe or a terminal)
local EBADF = 9
for _, stream in ipairs({ { io.stdin, "read" }, { io.stdout, "write" } }) do
	local _, err, errno = stream[1]:seek("cur")
	if errno == EBADF then
		io.stderr:write("prettypath: " .. stream[2] .. " error: " .. err .. "\n")
		os.exit(1)
	end
end

local prettypath = require("prettypath")
local opts = require("prettypath.opts")
local utils = require("prettypath.utils")

-- PRETTYPATH_COLORS first, so --colors wins over it; a bad one is only a warning (it may be exported for
-- programs that run prettypath for their lists)
local ok_env, env_err = pcall(opts.apply_env)
if not ok_env then
	io.stderr:write("prettypath: PRETTYPATH_COLORS ignored: " .. tostring(env_err) .. "\n")
end

-- a bad option or format fails once, up front, instead of on every line
local ok_args, args_err = pcall(opts.apply_args, arg)
local ok_format, format_err = true, nil
if ok_args then
	ok_format, format_err = pcall(utils.compile_format, opts.format)
end
if not (ok_args and ok_format) then
	-- on success pcall's second value is apply_args' result (opts), so pick the error by which call failed
	io.stderr:write("prettypath: " .. tostring(ok_args and format_err or args_err) .. "\n")
	os.exit(2)
end

local uv = require("luv")
local sep = opts.null == true and "\0" or "\n"
-- --line-buffered flushes after every record (stdio's line buffering would miss NUL-ended ones)
local flush = opts.line_buffered == true

local start_ns = uv.hrtime()
local warned = false
-- a failed write: a closed pipe (EPIPE: fzf exited, head) ends the run quietly, anything else (a full disk)
-- is an error
local EPIPE = 32
local function check_write(ok, err, errno)
	if not ok and errno ~= EPIPE then
		io.stderr:write("prettypath: write error: " .. tostring(err) .. "\n")
		os.exit(1)
	end
	return ok
end

-- the next piece of stdin as soon as there is one (stdio would wait for a full buffer), "" at its end, or nil
-- and an error
local function read_chunk()
	while true do
		local chunk, err, name = uv.fs_read(0, 65536, -1)
		-- EAGAIN: another program left the terminal or pipe non-blocking
		if chunk or name ~= "EAGAIN" then
			return chunk, err
		end
		uv.sleep(10)
	end
end

-- input records, each ended by sep (a last one without it counts). Lua's own io.lines would cut a line at a NUL
-- and take a read error for the end.
local read_err
local function records()
	local buf, pos, done = "", 1, false
	return function()
		while true do
			local e = buf:find(sep, pos, true)
			if e then
				local rec = buf:sub(pos, e - 1)
				pos = e + 1
				return rec
			elseif done then
				local rec = buf:sub(pos)
				buf, pos = "", 1
				return rec ~= "" and rec or nil
			end
			local chunk, err = read_chunk()
			if not chunk or chunk == "" then
				done, read_err = true, err
			else
				buf, pos = buf:sub(pos) .. chunk, 1
			end
		end
	end
end

for line in records() do
	-- a CRLF list (from Windows) ends its lines in CR; with --null a record is exact
	if not opts.null and line:byte(-1) == 13 then
		line = line:sub(1, -2)
	end
	local ok, out = pcall(prettypath.pretty_line, line)
	if not ok then
		-- never drop a record: a consumer pairing output with input relies on one record per path
		if not warned then
			io.stderr:write("prettypath: " .. tostring(out) .. " (passed through unformatted: " .. line .. ")\n")
			warned = true
		end
		out = line
	end
	if not check_write(io.write(out, sep)) or (flush and not check_write(io.stdout:flush())) then
		break
	end
end

check_write(io.stdout:flush())
if read_err then
	io.stderr:write("prettypath: read error: " .. read_err .. "\n")
	os.exit(1)
end

-- the report goes to stderr, so a pipeline (prettypath --output_stats | fzf) keeps only the paths
if opts.output_stats == true then
	local stats = prettypath.stats
	local elapsed_us = (uv.hrtime() - start_ns) / 1000
	local total, unassigned, missing = stats.total, #stats.unassigned, #stats.missing
	local err = io.stderr
	err:write("\n------\n\n")
	for _, path in ipairs(stats.unassigned) do
		err:write(path, "\n")
	end
	-- no paths: no percentage or average (they would divide by zero)
	local percentage = total > 0 and (math.floor(100 - unassigned / total * 100) .. "%") or "-"
	local average = total > 0 and string.format("%.2fμs", elapsed_us / total) or "-"
	err:write(
		"\n\nMissing:\t",
		missing,
		"\nUnassigned:\t",
		unassigned,
		"\nTotal:\t\t",
		total,
		"\nPercentage:\t",
		percentage,
		"\nAverage:\t",
		average,
		"\n\n"
	)
end
