@echo off
setlocal EnableExtensions
REM One-shot: load profile + modules, print [test_load] PASS, exit (needs Emerald ROM).

set "TOOLS=%~dp0"
set "BUNDLE=%TOOLS%.."
if not defined POKEMON_ACCESS_BIZHAWK_ROOT set "POKEMON_ACCESS_BIZHAWK_ROOT=%BUNDLE%"
set "LUA=%TOOLS%emu_test_load.lua"

if not defined BIZHAWK_HOME set "BIZHAWK_HOME=%BUNDLE%..\BizHawk-2.11-win-x64"
set "EMU=%BIZHAWK_HOME%\EmuHawk.exe"

if not defined POKEMON_ACCESS_ROM (
  set "POKEMON_ACCESS_ROM=%BUNDLE%..\Pokemon - Emerald Version (USA, Europe).gba"
)
set "ROM=%POKEMON_ACCESS_ROM%"

if not exist "%EMU%" (
  echo ERROR: EmuHawk not found: %EMU%
  echo Set BIZHAWK_HOME to your BizHawk folder.
  exit /b 1
)
if not exist "%ROM%" (
  echo ERROR: ROM not found: %ROM%
  echo Set POKEMON_ACCESS_ROM to your .gba file.
  exit /b 1
)

echo Running test load...
echo   ROM: %ROM%
echo   Lua: %LUA%

"%EMU%" --rom="%ROM%" --lua="%LUA%" --socket_ip=127.0.0.1 --socket_port=12345
exit /b %ERRORLEVEL%
