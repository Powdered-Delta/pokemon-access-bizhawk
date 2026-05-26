@echo off
setlocal EnableExtensions
REM Launch EmuHawk with pokemon.lua for Emerald testing.
REM Override paths with environment variables (see README.md).

set "TOOLS=%~dp0"
set "BUNDLE=%TOOLS%.."
if not defined POKEMON_ACCESS_BIZHAWK_ROOT set "POKEMON_ACCESS_BIZHAWK_ROOT=%BUNDLE%"
set "LUA=%POKEMON_ACCESS_BIZHAWK_ROOT%\pokemon.lua"

if not defined BIZHAWK_HOME set "BIZHAWK_HOME=%BUNDLE%..\BizHawk-2.11-win-x64"
set "EMU=%BIZHAWK_HOME%\EmuHawk.exe"

if not defined POKEMON_ACCESS_ROM (
  set "POKEMON_ACCESS_ROM=%BUNDLE%..\Pokemon - Emerald Version (USA, Europe).gba"
)
set "ROM=%POKEMON_ACCESS_ROM%"

if not exist "%EMU%" (
  echo ERROR: EmuHawk not found: %EMU%
  echo Set BIZHAWK_HOME to your BizHawk folder, e.g.:
  echo   set BIZHAWK_HOME=C:\path\to\BizHawk-2.11-win-x64
  exit /b 1
)
if not exist "%ROM%" (
  echo ERROR: ROM not found: %ROM%
  echo Set POKEMON_ACCESS_ROM to your .gba file.
  exit /b 1
)

echo Starting Pokemon Access (native)...
echo   Bundle: %POKEMON_ACCESS_BIZHAWK_ROOT%
echo   Auto-walk: Shift+K target, G avoid hazards, Shift+G allow NPC tiles
echo   Hotkeys: M map, J/K/L list, P path, O status

"%EMU%" --rom="%ROM%" --lua="%LUA%" --socket_ip=127.0.0.1 --socket_port=12345
exit /b %ERRORLEVEL%
