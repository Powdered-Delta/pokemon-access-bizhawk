-- Resolve ROM data pack directory (game/, message/, sounds/ under data/ or external path).
-- Called from pokemon.lua after POKEMON_ACCESS_BUNDLE_ROOT is set.
--
-- Override: POKEMON_ACCESS_DATA_PATH must contain game/<title>/<lang>/memory.lua (or bundle ./data/).
-- loadfile(...)() returns the resolved path string (trailing separator).

local sep = package.config:sub(1, 1)

local function to_dir(s)
	s = tostring(s or "")
	if s == "" then
		return ""
	end
	if s:sub(-1) ~= "/" and s:sub(-1) ~= "\\" then
		s = s .. sep
	end
	return s
end

local function valid_data_root(p)
	local marker = p .. "game" .. sep .. "emerald" .. sep .. "en" .. sep .. "memory.lua"
	local f = io.open(marker, "rb")
	if f then
		f:close()
		return true
	end
	return false
end

local bundle = _G.POKEMON_ACCESS_BUNDLE_ROOT
if type(bundle) ~= "string" or bundle == "" then
	error("POKEMON_ACCESS_BUNDLE_ROOT must be set before loading src/data_root.lua")
end
bundle = to_dir(bundle)

local override = rawget(_G, "POKEMON_ACCESS_DATA_PATH") or os.getenv("POKEMON_ACCESS_DATA_PATH")
if type(override) == "string" and override ~= "" then
	local p = to_dir(override:gsub("[/\\]$", ""))
	if valid_data_root(p) then
		return p
	end
	if console and console.writeline then
		console.writeline(
			"[bizhawk] POKEMON_ACCESS_DATA_PATH invalid (need game/emerald/en/memory.lua): "
				.. p
				.. " — using bundle data/"
		)
	end
end

local default = bundle .. "data" .. sep
if not valid_data_root(default) then
	error("[bizhawk] bundle data/ missing game/emerald/en/memory.lua — ROM pack incomplete")
end
return default
