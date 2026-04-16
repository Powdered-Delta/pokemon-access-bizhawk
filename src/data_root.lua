-- Resolve the game data directory (pokemon-access-style layout: pokemon.lua, game/, message/, sounds/, …).
-- Called from pokemon.lua launcher after setting _G.POKEMON_ACCESS_BUNDLE_ROOT (this repo root with trailing sep).
--
-- Override: global or env POKEMON_ACCESS_DATA_PATH = path to any clone/layout compatible with nuive/pokemon-access
-- (must contain pokemon.lua). If missing or invalid, uses bundle ./data/

return function()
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

	local bundle = _G.POKEMON_ACCESS_BUNDLE_ROOT
	if type(bundle) ~= "string" or bundle == "" then
		error("POKEMON_ACCESS_BUNDLE_ROOT must be set before loading src/data_root.lua")
	end
	bundle = to_dir(bundle)

	local override = rawget(_G, "POKEMON_ACCESS_DATA_PATH") or os.getenv("POKEMON_ACCESS_DATA_PATH")
	if type(override) == "string" and override ~= "" then
		local p = to_dir(override:gsub("[/\\]$", ""))
		local test = io.open(p .. "pokemon.lua", "rb")
		if test then
			test:close()
			return p
		end
		if console and console.writeline then
			console.writeline(
				"[bizhawk] POKEMON_ACCESS_DATA_PATH 无效（缺少 pokemon.lua）："
					.. p
					.. "pokemon.lua — 使用 bundle 内 data/"
			)
		end
	end

	return bundle .. "data" .. sep
end
