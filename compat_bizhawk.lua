-- compat_bizhawk.lua — patch VBA-rr-style globals when running under BizHawk.
-- Loaded only from pokemon-access-bizhawk/pokemon.lua. No-op on VBA-rr.

if not (event and event.on_bus_exec and emu and emu.getregister) then
	return
end
if memory.getregister then
	return
end

local bus = "System Bus"
pcall(memory.usememorydomain, bus)

local function arm_reg(name)
	if type(name) ~= "string" then
		return name
	end
	local n = name:match("^r([0-9]+)$")
	if n then
		return "R" .. n
	end
	return name
end

memory.getregister = function(reg)
	return emu.getregister(arm_reg(reg))
end

memory.readword = function(addr, domain)
	return memory.read_u16_le(addr, domain)
end

memory.readdword = function(addr, domain)
	return memory.read_u32_le(addr, domain)
end

memory.readdwordsigned = function(addr, domain)
	return memory.read_s32_le(addr, domain)
end

memory.readbytesigned = function(addr, domain)
	return memory.read_s8(addr, domain)
end

memory.readbyteunsigned = function(addr, domain)
	return memory.read_u8(addr, domain)
end

local read_bytes_as_array = memory.read_bytes_as_array
local readbyterange_orig = memory.readbyterange

memory.readbyterange = function(addr, len, domain)
	if read_bytes_as_array then
		return read_bytes_as_array(addr, len, domain)
	end
	local t = readbyterange_orig(addr, len, domain)
	local out = {}
	for i = 1, len do
		out[i] = t[i - 1]
	end
	return out
end

memory.gbromreadbyte = function(addr)
	return memory.readbyte(addr, "ROM")
end

local exec_guids = {}

memory.registerexec = function(addr, func)
	if type(addr) ~= "number" then
		return
	end
	local prev = exec_guids[addr]
	if prev and prev ~= "" then
		pcall(event.unregisterbyid, prev)
		exec_guids[addr] = nil
	end
	if func == nil then
		return
	end
	local name = string.format("pokemon_access_exec_%X", addr)
	local guid = event.on_bus_exec(function()
		func()
	end, addr, name, bus)
	exec_guids[addr] = guid
end

local write_guids = {}

memory.registerwrite = function(addr, func)
	if type(addr) ~= "number" then
		return
	end
	local prev = write_guids[addr]
	if prev and prev ~= "" then
		pcall(event.unregisterbyid, prev)
		write_guids[addr] = nil
	end
	if func == nil then
		return
	end
	local name = string.format("pokemon_access_write_%X", addr)
	local guid = event.on_bus_write(function()
		func()
	end, addr, name, bus)
	write_guids[addr] = guid
end

if not emu.platform then
	emu.platform = function()
		local id = emu.getsystemid()
		if id == "GBA" then
			return 0
		end
		if id == "GB" or id == "GBC" then
			return 1
		end
		return nil
	end
end

if input and input.get and not input.read then
	local input_get = input.get
	input.read = function()
		local t = input_get()
		t.xmouse = nil
		t.ymouse = nil
		return t
	end
end
