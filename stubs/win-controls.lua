-- Stub: no native win-controls dialog DLL. Non-interactive fallbacks.

local function log(title, caption)
	if console and console.writeline then
		console.writeline(string.format("[win-controls] %s — %s", tostring(title), tostring(caption)))
	end
end

return {
	inputbox = function(title, caption, default)
		log(title, caption)
		return default or ""
	end,
	combobox = function(title, caption, list, data)
		log(title, caption)
		if type(data) == "table" then
			local t = {}
			for j = 1, #data do
				t[j] = data[j]
			end
			return t
		end
		if type(data) == "number" and type(list) == "table" then
			if data >= 1 and data <= #list then
				return data
			end
			return 1
		end
		return 1
	end,
}
