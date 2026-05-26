-- BizHawk entry: File → Open Script → this file from disk.
-- Loads native engine (src/main.lua) only. Speech via socket_voice (no Tolk DLL).

local sep = package.config:sub(1, 1)

local function file_exists(path)
	local f = io.open(path, "rb")
	if f then
		f:close()
		return true
	end
	return false
end

local function is_bizhawk_launch_dir(d)
	if d == "" then
		return false
	end
	if d:sub(-1) ~= "/" and d:sub(-1) ~= "\\" then
		d = d .. sep
	end
	return file_exists(d .. "compat_bizhawk.lua") and file_exists(d .. "src" .. sep .. "main.lua")
end

local function dir_from_debug_source(raw)
	if not raw or raw == "" then
		return ""
	end
	if raw:byte(1) == 64 then
		raw = raw:sub(2)
	end
	if raw:sub(1, 1) == "=" then
		return ""
	end
	return raw:match("(.*[/\\])") or ""
end

local function this_dir_from_getinfo()
	for level = 1, 12 do
		local info = debug.getinfo(level, "S")
		if info and info.source then
			local d = dir_from_debug_source(info.source)
			if d ~= "" and is_bizhawk_launch_dir(d) then
				return d
			end
		end
	end
	return ""
end

local function getcwd_line()
	local p = io.popen("cd", "r")
	if not p then
		return nil
	end
	local line = p:read("*l")
	p:close()
	return line
end

local function this_dir_from_cwd()
	if type(POKEMON_ACCESS_BIZHAWK_ROOT) == "string" and POKEMON_ACCESS_BIZHAWK_ROOT ~= "" then
		local d = POKEMON_ACCESS_BIZHAWK_ROOT
		if is_bizhawk_launch_dir(d) then
			if d:sub(-1) ~= "/" and d:sub(-1) ~= "\\" then
				d = d .. sep
			end
			return d
		end
	end
	local cwd = getcwd_line()
	if not cwd or cwd == "" then
		return ""
	end
	if cwd:sub(-1) ~= "/" and cwd:sub(-1) ~= "\\" then
		cwd = cwd .. sep
	end
	local rels = {
		".." .. sep .. "pokemon-access-bizhawk" .. sep,
		".." .. sep .. ".." .. sep .. "pokemon-access-bizhawk" .. sep,
		"pokemon-access-bizhawk" .. sep,
	}
	for _, rel in ipairs(rels) do
		local d = cwd .. rel
		if is_bizhawk_launch_dir(d) then
			return d
		end
	end
	return ""
end

local this_dir = this_dir_from_getinfo()
if this_dir == "" then
	this_dir = this_dir_from_cwd()
end
if this_dir == "" then
	error(
		"pokemon-access-bizhawk: cannot locate this folder (no file path in debug info, cwd probe failed).\n"
			.. "Fix: use File → Open Script and pick pokemon-access-bizhawk/pokemon.lua from disk; OR set before running:\n"
			.. "  POKEMON_ACCESS_BIZHAWK_ROOT = [[D:\\WorkSpace\\Dev\\pokemon-access\\pokemon-access-bizhawk]]"
	)
end
if this_dir:sub(-1) ~= "/" and this_dir:sub(-1) ~= "\\" then
	this_dir = this_dir .. sep
end

_G.POKEMON_ACCESS_BUNDLE_ROOT = this_dir
local data_root = assert(loadfile(this_dir .. "src" .. sep .. "data_root.lua"))()
if type(data_root) ~= "string" or data_root == "" then
	error("pokemon-access-bizhawk: data_root must be a non-empty string, got " .. type(data_root))
end
_G.POKEMON_ACCESS_DATA_ROOT = data_root

package.path = data_root .. "?.lua;" .. package.path

local message_lang = "en"
if type(POKEMON_ACCESS_NATIVE_OPTS) == "table" and type(POKEMON_ACCESS_NATIVE_OPTS.data) == "string" then
	message_lang = POKEMON_ACCESS_NATIVE_OPTS.data
end
local message_mod = require("message")
message_mod.set_strings(message_lang)
_G.message = message_mod

-- Legacy module name "tolk" → socket speech (EmeraldAccess-style bytes, not Tolk DLL).
local socket_voice = assert(loadfile(this_dir .. "src" .. sep .. "socket_voice.lua"))()
package.preload["tolk"] = function()
	return {
		output = socket_voice.output,
		silence = socket_voice.silence,
	}
end

local compat = loadfile(this_dir .. "compat_bizhawk.lua")
if compat then
	compat()
end

do
	local U = 0xFFFFFFFF
	local function u32(x)
		return x & U
	end

	_G.bit = {
		band = function(a, b)
			return u32(a) & u32(b)
		end,
		bor = function(a, b)
			return u32(a) | u32(b)
		end,
		bxor = function(a, b)
			return u32(a) ~ u32(b)
		end,
		bnot = function(x)
			return u32(~u32(x))
		end,
		lshift = function(a, n)
			n = n % 64
			if n >= 32 then
				return 0
			end
			return u32(u32(a) << n)
		end,
		rshift = function(a, n)
			n = n % 64
			if n >= 32 then
				return 0
			end
			return math.floor(u32(a) / (2 ^ n))
		end,
	}
end

if unpack == nil and table.unpack then
	unpack = table.unpack
end

if math and rawget(math, "pow") == nil then
	math.pow = function(x, y)
		return x ^ y
	end
end

dofile(this_dir .. "src" .. sep .. "main.lua")
