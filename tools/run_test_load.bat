@echo off
setlocal EnableExtensions
REM One-shot: load profile + modules, print [test_load] PASS, exit (needs Emerald ROM).

set "TOOLS=%~dp0"
set "BUNDLE=%TOOLS%.."
set "REPO=%BUNDLE%.."
set "EMU=%REPO%\BizHawk-2.11-win-x64\EmuHawk.exe"
set "ROM=%REPO%\Pokemon - Emerald Version (USA, Europe).gba"
set "LUA=%TOOLS%emu_test_load.lua"

if not exist "%EMU%" (
  echo ERROR: EmuHawk not found: %EMU%
  exit /b 1
)
if not exist "%ROM%" (
  echo ERROR: ROM not found: %ROM%
  exit /b 1
)

set "POKEMON_ACCESS_BIZHAWK_ROOT=%BUNDLE%"
echo Running test load...
echo   ROM: %ROM%
echo   Lua: %LUA%

"%EMU%" --rom="%ROM%" --lua="%LUA%" --socket_ip=127.0.0.1 --socket_port=12345
exit /b %ERRORLEVEL%
