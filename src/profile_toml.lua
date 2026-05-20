-- Minimal TOML 1.0 subset for ROM profile files (no multiline strings).
-- Supports: # comments, [section], [a.b.c], key = value (string/int/hex/bool/array of numbers).

local M = {}

local function trim(s)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function strip_comment(line)
	local in_quote = false
	local quote = nil
	local out = {}
	for i = 1, #line do
		local c = line:sub(i, i)
		if not in_quote and c == "#" then
			break
		end
		if c == '"' or c == "'" then
			if not in_quote then
				in_quote = true
				quote = c
			elseif quote == c then
				in_quote = false
				quote = nil
			end
		end
		out[#out + 1] = c
	end
	return table.concat(out)
end

local function parse_bool(s)
	if s == "true" then
		return true
	end
	if s == "false" then
		return false
	end
	return nil
end

local function parse_number(s)
	local b = parse_bool(s)
	if b ~= nil then
		return b
	end
	if s:match("^0[xX]([0-9a-fA-F]+)$") then
		return tonumber(s:match("^0[xX]([0-9a-fA-F]+)$"), 16)
	end
	return tonumber(s)
end

local function parse_string(s)
	if s:sub(1, 1) == '"' and s:sub(-1) == '"' and #s >= 2 then
		return s:sub(2, -2)
	end
	if s:sub(1, 1) == "'" and s:sub(-1) == "'" and #s >= 2 then
		return s:sub(2, -2)
	end
	return nil
end

local function parse_array(s)
	if s:sub(1, 1) ~= "[" or s:sub(-1) ~= "]" then
		return nil
	end
	local inner = trim(s:sub(2, -2))
	if inner == "" then
		return {}
	end
	local arr = {}
	for part in inner:gmatch("[^,]+") do
		part = trim(part)
		local n = parse_number(part)
		if n == nil then
			local str = parse_string(part)
			if str == nil then
				return nil
			end
			arr[#arr + 1] = str
		else
			arr[#arr + 1] = n
		end
	end
	return arr
end

function M.parse_value(raw)
	raw = trim(raw)
	if raw == "" then
		return nil
	end
	local str = parse_string(raw)
	if str ~= nil then
		return str
	end
	local arr = parse_array(raw)
	if arr ~= nil then
		return arr
	end
	return parse_number(raw)
end

local function set_nested(root, path, value)
	local t = root
	for i = 1, #path - 1 do
		local key = path[i]
		if type(t[key]) ~= "table" then
			t[key] = {}
		end
		t = t[key]
	end
	t[path[#path]] = value
end

function M.parse(text)
	local root = {}
	local current_path = {}

	for line in (text .. "\n"):gmatch("(.-)\r?\n") do
		line = strip_comment(line)
		line = trim(line)
		if line == "" then
			-- skip
		elseif line:sub(1, 1) == "[" and line:sub(-1) == "]" then
			local header = trim(line:sub(2, -2))
			current_path = {}
			if header ~= "" then
				for part in header:gmatch("[^%.]+") do
					current_path[#current_path + 1] = part
				end
			end
		else
			local key, val = line:match("^([^=]+)=(.+)$")
			if key then
				key = trim(key)
				val = M.parse_value(val)
				if #current_path == 0 then
					root[key] = val
				else
					local path = {}
					for i = 1, #current_path do
						path[i] = current_path[i]
					end
					path[#path + 1] = key
					set_nested(root, path, val)
				end
			end
		end
	end

	return root
end

function M.load_file(path)
	local f, err = io.open(path, "rb")
	if not f then
		return nil, err or path
	end
	local text = f:read("*a")
	f:close()
	return M.parse(text), nil
end

return M
