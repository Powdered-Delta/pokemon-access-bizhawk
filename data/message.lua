-- i18n helper for ROM data tables (chars.lua calls message.translate at load time).
-- String tables live in data/message/<lang>.lua (upstream pokemon-access layout).

local strings = {}

local M = {}

function M.set_strings(lang)
	lang = tostring(lang or "en")
	local root = rawget(_G, "POKEMON_ACCESS_DATA_ROOT") or ""
	local sep = package.config:sub(1, 1)
	if root ~= "" and root:sub(-1) ~= "/" and root:sub(-1) ~= "\\" then
		root = root .. sep
	end
	local path = root .. "message" .. sep .. lang .. ".lua"
	local chunk, err = loadfile(path, "t")
	if not chunk then
		error("[message] cannot load " .. path .. ": " .. tostring(err))
	end
	local captured
	local env = setmetatable({}, {
		__index = _G,
		__newindex = function(_, k, v)
			if k == "strings" then
				captured = v
			end
		end,
	})
	local ok, perr = pcall(function()
		chunk = assert(loadfile(path, "t", env))
		chunk()
	end)
	if not ok then
		error("[message] " .. path .. ": " .. tostring(perr))
	end
	if type(captured) ~= "table" then
		error("[message] " .. path .. " did not define strings table")
	end
	strings = captured
	return true
end

function M.translate(id, ...)
	local message = strings[id] or id
	for i = 1, select("#", ...) do
		message = string.gsub(message, "%%" .. i, tostring(select(i, ...)))
	end
	return message
end

return M
