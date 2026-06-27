@echo off
title Compilador Automatico - Batalla Naval UMSS
cls

echo ===================================================
echo   BUSCANDO VISUAL STUDIO (x64)...
echo ===================================================
echo.

REM --- vswhere SIEMPRE esta en esta ruta fija ---
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"

if not exist "%VSWHERE%" goto :sin_vswhere

REM --- Pedir a vswhere la ruta de instalacion con herramientas C++/MASM ---
set "VSPATH="
for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VSPATH=%%i"

if not defined VSPATH goto :sin_cpp

set "VCVARS=%VSPATH%\VC\Auxiliary\Build\vcvars64.bat"
if not exist "%VCVARS%" goto :sin_vcvars

echo   Encontrado en: %VSPATH%
echo.
echo ===================================================
echo   CARGANDO ENTORNO DE VISUAL STUDIO x64...
echo ===================================================
call "%VCVARS%"
if %errorlevel% neq 0 goto :error

echo.
echo ===================================================
echo   COMPILANDO MODULOS EN ENSAMBLADOR (x86-64)
echo ===================================================
echo.

echo [1/7] Compilando main.asm...
ml64 /c main.asm
if %errorlevel% neq 0 goto :error

echo [2/7] Compilando render.asm...
ml64 /c render.asm
if %errorlevel% neq 0 goto :error

echo [3/7] Compilando placement.asm...
ml64 /c placement.asm
if %errorlevel% neq 0 goto :error

echo [4/7] Compilando hover.asm...
ml64 /c hover.asm
if %errorlevel% neq 0 goto :error

echo [5/7] Compilando battle.asm...
ml64 /c battle.asm
if %errorlevel% neq 0 goto :error

echo [6/7] Compilando fpu.asm...
ml64 /c fpu.asm
if %errorlevel% neq 0 goto :error

echo.
echo ===================================================
echo   ENLAZANDO OBJETOS Y GENERANDO EJECUTABLE (.EXE)
echo ===================================================
echo.

echo [7/7] Enlazando objetos...
link /SUBSYSTEM:WINDOWS /ENTRY:mainCRTStartup /OUT:BatallaNaval.exe main.obj render.obj placement.obj hover.obj battle.obj fpu.obj user32.lib kernel32.lib gdi32.lib
if %errorlevel% neq 0 goto :error

echo.
echo ===================================================
echo   COMPILACION EXITOSA  -  Iniciando el juego...
echo ===================================================
echo.
start BatallaNaval.exe
goto :end

:sin_vswhere
echo ***************************************************
echo   ERROR: No se encontro vswhere.exe.
echo   Visual Studio / Build Tools no parece instalado.
echo ***************************************************
pause
goto :end

:sin_cpp
echo ***************************************************
echo   ERROR: No se encontraron las herramientas de C++.
echo   Abre el "Visual Studio Installer", Modificar, y marca:
echo     "Desarrollo para el escritorio con C++"
echo ***************************************************
pause
goto :end

:sin_vcvars
echo ***************************************************
echo   ERROR: No se encontro vcvars64.bat.
echo   Ruta esperada: %VSPATH%\VC\Auxiliary\Build\
echo ***************************************************
pause
goto :end

:error
echo.
echo ***************************************************
echo   ERROR: Fallo en la compilacion o el enlazado.
echo   Revisa los mensajes anteriores para mas detalles.
echo ***************************************************
pause

:end