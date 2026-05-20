-- Outbound speech compatible with PokemonEmeraldAccess-style socket protocol:
-- https://github.com/N0N0CE/PokemonEmeraldAccess — voice_string uses command byte 2 + UTF-8-ish encoding,
-- then comm.socketServerSendBytes (BizHawk Lua "comm" library; requires --socket_ip / --socket_port).
-- No Tolk / no HTTP TTS in this path.

local M = {}

--- Same idea as PokemonEmeraldAccess access27032022.lua `lua_string_to_data_string` (command ~= 1 branch).
---@return table|nil byte array index 1 = command, rest = payload bytes (Lua 1-based table for NLua)
local function lua_string_to_data_string(str, command)
	if str == nil then
		return nil
	end
	if type(str) == "number" then
		str = tostring(str)
	end
	local data_str = {}
	local j = 2
	data_str[1] = command
	if command ~= 1 then
		local special_ch = false
		for i = 2, #str + 1 do
			local ch = string.byte(str, i - 1)
			if ch ~= 195 then
				if special_ch then
					ch = ch + 0x40
				end
				data_str[j] = ch
				j = j + 1
				special_ch = false
			else
				special_ch = true
			end
		end
	else
		for i = 2, #str + 1 do
			data_str[j] = string.byte(str, i - 1)
			j = j + 1
		end
	end
	return data_str
end

function M.connected()
	local c = rawget(_G, "comm")
	if not c or type(c.socketServerIsConnected) ~= "function" then
		return false
	end
	local ok, v = pcall(c.socketServerIsConnected)
	return ok and v
end

--- Send voice line (command 2 matches PokemonEmeraldAccess voice_string default).
function M.send_voice(str, command)
	command = command or 2
	local bytes = lua_string_to_data_string(str, command)
	if not bytes then
		return false
	end
	local c = rawget(_G, "comm")
	if not c or type(c.socketServerSendBytes) ~= "function" then
		return false
	end
	if not M.connected() then
		return false
	end
	local ok = pcall(c.socketServerSendBytes, bytes)
	return ok
end

--- Log to console always; mirror bytes to socket when connected (EmeraldAccess architecture).
function M.output(s)
	s = tostring(s)
	if console and console.writeline then
		console.writeline(s)
	end
	if rawget(_G, "POKEMON_ACCESS_VOICE_DEBUG") then
		if console and console.writeline then
			console.writeline("[socket_voice] connected=" .. tostring(M.connected()))
		end
	end
	M.send_voice(s, 2)
end

function M.silence()
	-- No-op: upstream calls tolk.silence(); Emerald controller may add stop-byte later.
end

return M
