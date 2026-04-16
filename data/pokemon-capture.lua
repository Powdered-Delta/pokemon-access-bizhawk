ENABLE_CAPTURE = true
DEBUG_LOG = true

local scriptpath = debug.getinfo(1, "S").source:sub(2):match("(.*[/\\])")
dofile(scriptpath .. "pokemon.lua")
