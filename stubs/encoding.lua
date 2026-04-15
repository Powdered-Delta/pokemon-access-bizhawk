-- Stub: UTF-8 ↔ UTF-16 LE without kernel32/FFI (BMP + surrogate pairs).

local M = {}

function M.to_utf16(s)
	local parts = {}
	for _, cp in utf8.codes(s) do
		if cp <= 0xFFFF then
			parts[#parts + 1] = string.char(cp & 0xFF, (cp >> 8) & 0xFF)
		else
			local v = cp - 0x10000
			local w1 = 0xD800 + (v >> 10)
			local w2 = 0xDC00 + (v & 0x3FF)
			parts[#parts + 1] = string.char(w1 & 0xFF, (w1 >> 8) & 0xFF, w2 & 0xFF, (w2 >> 8) & 0xFF)
		end
	end
	parts[#parts + 1] = "\0\0"
	return table.concat(parts)
end

function M.to_utf8(w)
	if type(w) ~= "string" or #w < 2 then
		return ""
	end
	local out = {}
	local i = 1
	while i + 1 <= #w do
		local lo, hi = w:byte(i), w:byte(i + 1)
		if lo == 0 and hi == 0 then
			break
		end
		local c = lo + hi * 256
		if c >= 0xD800 and c <= 0xDBFF and i + 3 <= #w then
			local lo2, hi2 = w:byte(i + 2), w:byte(i + 3)
			local c2 = lo2 + hi2 * 256
			if c2 >= 0xDC00 and c2 <= 0xDFFF then
				local cp = 0x10000 + ((c - 0xD800) << 10) + (c2 - 0xDC00)
				out[#out + 1] = utf8.char(cp)
				i = i + 4
			else
				out[#out + 1] = utf8.char(c)
				i = i + 2
			end
		else
			out[#out + 1] = utf8.char(c)
			i = i + 2
		end
	end
	return table.concat(out)
end

return M
