-- Build sorted key lists from BizHawk input (upstream pokemon-access style).

local M = {}

function M.sorted_pressed(kbd)
	local pressed = {}
	for k, v in pairs(kbd or {}) do
		if v and k ~= "capslock" and k ~= "numlock" and k ~= "scrolllock" then
			pressed[#pressed + 1] = string.lower(tostring(k))
		end
	end
	table.sort(pressed)
	return pressed
end

function M.same_keys(a, b)
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		if a[i] ~= b[i] then
			return false
		end
	end
	return true
end

function M.match_combo(pressed, combo)
	if #pressed ~= #combo then
		return false
	end
	for i = 1, #combo do
		if pressed[i] ~= string.lower(combo[i]) then
			return false
		end
	end
	return true
end

function M.edge_combo(pressed, last_pressed, combo)
	if M.same_keys(pressed, last_pressed) then
		return false
	end
	return M.match_combo(pressed, combo)
end

return M
