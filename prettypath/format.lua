local function round(num)
	return math.floor(num + 0.5)
end

-- seconds -> "now" (under 45s) or a count and a unit: 5m, 3h, 2d, 1w, 4mo, 2y
local function span(seconds)
	if seconds < 45 then
		return "now"
	end
	local minutes = seconds / 60
	if minutes < 59.5 then
		return round(minutes) .. "m"
	end
	local hours = minutes / 60
	if hours < 23.5 then
		return round(hours) .. "h"
	end
	local days = hours / 24
	if days < 7.5 then
		return round(days) .. "d"
	end
	local weeks = days / 7
	if weeks < 4.5 then
		return round(weeks) .. "w"
	end
	local months = days / 30
	if months < 11.5 then
		return round(months) .. "mo"
	end
	-- 11.5 months is under a year: never "0y"
	return math.max(1, round(days / 365.25)) .. "y"
end

-- "3h ago", or "in 3h" for a time in the future (a clock ahead, a file dated forward)
local time_ago = function(time)
	local diff = os.difftime(os.time(), time)
	local text = span(math.abs(diff))
	if text == "now" then
		return text
	end
	return diff < 0 and ("in " .. text) or (text .. " ago")
end

-- shown for a metadata token without data (a missing file, or --stat_file=false)
local NONE = "-"

-- sec: a time; ago: relative ("3h ago"); fmt: an os.date format for an absolute time (default "%x %X")
local format_time = function(sec, ago, fmt)
	if sec == nil then
		return NONE
	end
	if ago == true then
		return time_ago(sec)
	end
	-- %a	abbreviated weekday name (e.g., Wed)
	-- %A	full weekday name (e.g., Wednesday)
	-- %b	abbreviated month name (e.g., Sep)
	-- %B	full month name (e.g., September)
	-- %c	date and time (e.g., 09/16/98 23:48:10)
	-- %d	day of the month (16) [01-31]
	-- %H	hour, using a 24-hour clock (23) [00-23]
	-- %I	hour, using a 12-hour clock (11) [01-12]
	-- %M	minute (48) [00-59]
	-- %m	month (09) [01-12]
	-- %p	either "am" or "pm" (pm)
	-- %S	second (10) [00-61]
	-- %w	weekday (3) [0-6 = Sunday-Saturday]
	-- %x	date (e.g., 09/16/98)
	-- %X	time (e.g., 23:48:10)
	-- %Y	full year (1998)
	-- %y	two-digit year (98) [00-99]
	return os.date(fmt or "%x %X", sec)
end

-- bytes -> "0 B", "1.5 KB", "12.34 MB": a power of 1024, at most two decimals
local units = { "B", "KB", "MB", "GB", "TB", "PB", "EB" }
local format_size = function(bytes)
	if bytes == nil then
		return NONE
	end
	local value, unit = bytes, 1
	while value >= 1024 and unit < #units do
		value, unit = value / 1024, unit + 1
	end
	local rounded = tonumber(("%.2f"):format(value))
	-- 1048575 bytes round up to 1024 KB: the next unit's 1
	if rounded >= 1024 and unit < #units then
		rounded, unit = 1, unit + 1
	end
	return ("%.14g %s"):format(rounded, units[unit])
end

return {
	time = format_time,
	size = format_size,
	NONE = NONE,
}
