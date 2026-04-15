-- Stub: IEEE CRC-32 (same polynomial as zlib / common Windows crc32.dll).
-- Used by get_game_checksum(); must match VBA build for hack table lookups.

local POL = 0xEDB88320
local tab = {}
for i = 0, 255 do
	local c = i
	for _ = 1, 8 do
		if (c & 1) ~= 0 then
			c = (c >> 1) ~ POL
		else
			c = c >> 1
		end
		c = c & 0xFFFFFFFF
	end
	tab[i] = c
end

local function crc32(data, seed)
	if type(data) ~= "table" and type(data) ~= "string" then
		return nil
	end
	local crc = (seed or 0) & 0xFFFFFFFF
	if crc == 0 then
		crc = 0xFFFFFFFF
	end
	if type(data) == "string" then
		for i = 1, #data do
			local b = data:byte(i)
			crc = (tab[(crc ~ b) & 0xFF] ~ (crc >> 8)) & 0xFFFFFFFF
		end
	elseif type(data) == "table" then
		for i = 1, #data do
			local b = data[i] & 0xFF
			crc = (tab[(crc ~ b) & 0xFF] ~ (crc >> 8)) & 0xFFFFFFFF
		end
	end
	return (~crc) & 0xFFFFFFFF
end

return { crc32 = crc32 }
