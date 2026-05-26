@echo off
setlocal EnableExtensions
REM Launch EmuHawk with pokemon.lua for manual M3 auto-walk testing.

set "TOOLS=%~dp0"
set "BUNDLE=%TOOLS%.."
set "REPO=%BUNDLE%.."
set "EMU=%REPO%\BizHawk-2.11-win-x64\EmuHawk.exe"
set "ROM=%REPO%\Pokemon - Emerald Version (USA, Europe).gba"
set "LUA=%BUNDLE%\pokemon.lua"

if not exist "%EMU%" (
  echo ERROR: EmuHawk not found: %EMU%
  exit /b 1
)
if not exist "%ROM%" (
  echo ERROR: ROM not found: %ROM%
  exit /b 1
)

set "POKEMON_ACCESS_BIZHAWK_ROOT=%BUNDLE%"
echo Starting Pokemon Access (native)...
echo   Auto-walk: Shift+K set target, or G with a list item that has x,y.
echo   Optional: POKEMON_ACCESS_AUTO_WALK_TARGET=10,8
echo   Hotkeys: M map, J/K/L list, P path, G auto-walk avoid NPCs, Shift+G allow battle, O status.

"%EMU%" --rom="%ROM%" --lua="%LUA%" --socket_ip=127.0.0.1 --socket_port=12345
exit /b %ERRORLEVEL%
