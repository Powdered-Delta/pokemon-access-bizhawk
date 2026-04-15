-- BizHawk: no Tolk/FFI. Speech backends (pick one):
--
-- 1) Neural / HTTP TTS (recommended): set global or env
--    POKEMON_ACCESS_TTS_URL = "http://127.0.0.1:8787/speak"
--    POST application/x-www-form-urlencoded with field "payload" = UTF-8 text
--    (same shape as BizHawk comm.httpPost). Your server should enqueue/play audio.
--    Uses %TEMP% + start /B + curl.exe (non-blocking). Optional:
--    POKEMON_ACCESS_TTS_TIMEOUT_SEC = number (default 8)
--    POKEMON_ACCESS_TTS_USE_COMM = true  → try comm.httpPost first (blocks; needs --url-post/--url-get)
--
-- 2) Legacy Windows SAPI: POKEMON_ACCESS_SPEECH_POWERSHELL = true
--    (PowerShell + System.Speech; writes %TEMP%\pokemon_access_speak* files)
--
-- POKEMON_ACCESS_SPEECH = false  →  console only (no network / no PowerShell)
-- POKEMON_ACCESS_SPEECH_DEBUG = true → log spawn / HTTP hints

local sep = package.config:sub(1, 1)

local function log_line(s)
	if console and console.writeline then
		console.writeline(tostring(s))
	end
end

local function to_win_path(p)
	return (tostring(p):gsub("/", "\\"))
end

local function temp_dir()
	local t = os.getenv("TEMP") or os.getenv("TMP") or "."
	return t:gsub("[/\\]$", "")
end

local function tts_url()
	local u = rawget(_G, "POKEMON_ACCESS_TTS_URL")
	if type(u) == "string" and u ~= "" then
		return u
	end
	u = os.getenv("POKEMON_ACCESS_TTS_URL")
	if type(u) == "string" and u ~= "" then
		return u
	end
	return nil
end

local function tts_timeout_sec()
	local v = rawget(_G, "POKEMON_ACCESS_TTS_TIMEOUT_SEC") or os.getenv("POKEMON_ACCESS_TTS_TIMEOUT_SEC")
	local n = tonumber(v)
	if n and n > 0 and n < 120 then
		return math.floor(n)
	end
	return 8
end

--- application/x-www-form-urlencoded: percent-encode UTF-8 bytes (payload=…)
local function form_escape(s)
	s = tostring(s)
	local r = {}
	for i = 1, #s do
		local b = string.byte(s, i)
		if (b >= 48 and b <= 57) or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 45 or b == 46 or b == 95 or b == 126 then
			r[#r + 1] = string.char(b)
		else
			r[#r + 1] = string.format("%%%02X", b)
		end
	end
	return table.concat(r)
end

local function curl_exe()
	local root = os.getenv("SystemRoot") or "C:\\Windows"
	local p = to_win_path(root .. "\\System32\\curl.exe")
	local fh = io.open(p, "rb")
	if fh then
		fh:close()
		return p
	end
	return "curl.exe"
end

local function q_cmd_arg(s)
	return '"' .. tostring(s):gsub('"', '\\"') .. '"'
end

-- .cmd line: inside double quotes, double any " for cmd.exe
local function q_bat_inner(s)
	return '"' .. tostring(s):gsub('"', '""') .. '"'
end

local function speak_http_comm(url, text)
	if not rawget(_G, "POKEMON_ACCESS_TTS_USE_COMM") then
		return false
	end
	local c = rawget(_G, "comm")
	if not c or type(c.httpPost) ~= "function" then
		return false
	end
	local ok, res = pcall(c.httpPost, url, text)
	if ok and res ~= nil then
		if _G.POKEMON_ACCESS_SPEECH_DEBUG then
			log_line("[tolk] comm.httpPost ok, len=" .. tostring(type(res) == "string" and #res or 0))
		end
		return true
	end
	if _G.POKEMON_ACCESS_SPEECH_DEBUG then
		log_line("[tolk] comm.httpPost skipped/failed: " .. tostring(ok) .. " " .. tostring(res))
	end
	return false
end

local function write_and_run_curl(url, body_path)
	local dir = temp_dir()
	local bat = dir .. sep .. "pokemon_access_tts.cmd"
	local f, err = io.open(bat, "wb")
	if not f then
		log_line("[tolk] cannot write tts .cmd: " .. tostring(err))
		return false
	end
	local curl = curl_exe()
	local body_win = to_win_path(body_path)
	local tmo = tts_timeout_sec()
	f:write("@echo off\r\n")
	f:write(
		"start "
			.. q_bat_inner("")
			.. " /B "
			.. q_bat_inner(curl)
			.. " -s -S -m "
			.. tostring(tmo)
			.. " -H "
			.. q_bat_inner("Content-Type: application/x-www-form-urlencoded")
			.. " --data-binary "
			.. q_bat_inner("@" .. body_win)
			.. " "
			.. q_bat_inner(url)
			.. "\r\n"
	)
	f:close()

	local cmd = q_cmd_arg(bat)
	if _G.POKEMON_ACCESS_SPEECH_DEBUG then
		log_line("[tolk] tts curl bat: " .. cmd)
	end

	if os.execute then
		local ok, a = pcall(os.execute, cmd)
		if ok and (a == true or a == 0 or a == nil) then
			return true
		end
	end
	if io.popen then
		local h = io.popen("cmd /c " .. cmd .. " & exit 0", "r")
		if h then
			h:read("*a")
			h:close()
			return true
		end
	end
	if not _G.POKEMON_ACCESS_SPEECH_WARNED then
		_G.POKEMON_ACCESS_SPEECH_WARNED = true
		log_line("[tolk] TTS curl spawn failed. Console text only.")
	end
	return false
end

local function speak_http(text, url)
	if speak_http_comm(url, text) then
		return
	end
	local dir = temp_dir()
	local id = tostring(os.time()) .. "_" .. tostring(math.random(100000, 999999))
	local body_path = dir .. sep .. "pokemon_access_tts_" .. id .. ".txt"
	local body = "payload=" .. form_escape(text)
	local fh, ferr = io.open(body_path, "wb")
	if not fh then
		log_line("[tolk] cannot write TTS body: " .. tostring(ferr))
		return
	end
	fh:write(body)
	fh:close()
	write_and_run_curl(url, body_path)
end

-- ----- legacy PowerShell SAPI (opt-in) -----

local function powershell_exe()
	local root = os.getenv("SystemRoot") or "C:\\Windows"
	local p = to_win_path(root .. "\\System32\\WindowsPowerShell\\v1.0\\powershell.exe")
	local fh = io.open(p, "rb")
	if fh then
		fh:close()
		return p
	end
	return "powershell.exe"
end

local function ensure_runner()
	local dir = temp_dir()
	local runner = dir .. sep .. "pokemon_access_speak_runner.ps1"
	local ex = io.open(runner, "rb")
	if ex then
		ex:close()
		return runner
	end
	local f, err = io.open(runner, "wb")
	if not f then
		log_line("[tolk] cannot write runner: " .. tostring(err))
		return nil
	end
	f:write(
		"param([string]$Path)\n"
			.. "Add-Type -AssemblyName System.Speech\n"
			.. "$v = New-Object System.Speech.Synthesis.SpeechSynthesizer\n"
			.. "$t = [IO.File]::ReadAllText($Path, [Text.UTF8Encoding]::new($false))\n"
			.. "$v.Speak($t)\n"
	)
	f:close()
	return runner
end

local function write_and_run_bat(ps, runner, txt)
	local dir = temp_dir()
	local bat = dir .. sep .. "pokemon_access_speak.cmd"
	local f, err = io.open(bat, "wb")
	if not f then
		log_line("[tolk] cannot write .cmd: " .. tostring(err))
		return false
	end
	f:write("@echo off\r\n")
	f:write(
		"start "
			.. q_bat_inner("")
			.. " /B "
			.. q_bat_inner(ps)
			.. " -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "
			.. q_bat_inner(to_win_path(runner))
			.. " "
			.. q_bat_inner(to_win_path(txt))
			.. "\r\n"
	)
	f:close()

	local cmd = q_cmd_arg(bat)
	if _G.POKEMON_ACCESS_SPEECH_DEBUG then
		log_line("[tolk] run: " .. cmd)
	end

	if os.execute then
		local ok, a, b, c = pcall(os.execute, cmd)
		if ok and (a == true or a == 0 or a == nil) then
			return true
		end
		if ok and type(a) == "number" and a ~= 0 and _G.POKEMON_ACCESS_SPEECH_DEBUG then
			log_line("[tolk] os.execute exit: " .. tostring(a) .. " " .. tostring(b) .. " " .. tostring(c))
		end
	end

	if io.popen then
		local h = io.popen("cmd /c " .. cmd .. " & exit 0", "r")
		if h then
			h:read("*a")
			h:close()
			return true
		end
	end

	if not _G.POKEMON_ACCESS_SPEECH_WARNED then
		_G.POKEMON_ACCESS_SPEECH_WARNED = true
		log_line("[tolk] speech spawn failed (os.execute/io.popen). Console text only.")
	end
	return false
end

local function speak_sapi(text)
	if _G.POKEMON_ACCESS_SPEECH_POWERSHELL ~= true then
		return
	end
	if sep ~= "\\" then
		return
	end

	local dir = temp_dir()
	local txt = dir .. sep .. "pokemon_access_speak.txt"
	local fh, err = io.open(txt, "wb")
	if not fh then
		log_line("[tolk] cannot write text file: " .. tostring(err))
		return
	end
	fh:write("\239\187\191")
	fh:write(text)
	fh:close()

	local runner = ensure_runner()
	if not runner then
		return
	end

	local ps = powershell_exe()
	write_and_run_bat(ps, runner, txt)
end

local function speak_voice(text)
	if type(text) ~= "string" or text == "" then
		return
	end
	local url = tts_url()
	if url then
		speak_http(text, url)
		return
	end
	speak_sapi(text)
end

return {
	output = function(s)
		s = tostring(s)
		log_line(s)
		if _G.POKEMON_ACCESS_SPEECH == false then
			return
		end
		speak_voice(s)
	end,
	silence = function() end,
}
