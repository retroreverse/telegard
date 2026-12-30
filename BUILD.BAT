@echo off
rem Build Telegard BBS v3.01 (TELEGARD.EXE + TELEGARD.OVR)
rem Requires: Borland Pascal 7.0 BPC + TP 7.01 TURBO.TPL on PATH (or set BPC=path\to\BPC.EXE)
set OUTDIR=%1
if .%OUTDIR%==. set OUTDIR=BUILD
set COMP=%BPC%
if .%COMP%==. set COMP=BPC
if not exist %OUTDIR%\NUL mkdir %OUTDIR%
%COMP% /B /E%OUTDIR% /U%OUTDIR%;SRC;VENDOR /ISRC /OSRC;VENDOR SRC\TELEGARD.PAS
if errorlevel 1 goto fail
echo.
echo Build succeeded: %OUTDIR%\TELEGARD.EXE and %OUTDIR%\TELEGARD.OVR
goto done
:fail
echo.
echo Build FAILED. Ensure Borland Pascal 7.0 BPC + TP 7.01 TURBO.TPL BPC.EXE is on PATH or set BPC=path\to\BPC.EXE
:done
set OUTDIR=
set COMP=
