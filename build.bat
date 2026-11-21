@echo off
rem Build MARIO.COM. Warnings are treated as errors (the assignment wants zero).
nasm -f bin -w+all -w+error src\main.asm -o MARIO.COM -I src\
if errorlevel 1 (
    echo.
    echo BUILD FAILED
    exit /b 1
)
for %%F in (MARIO.COM) do echo BUILD OK - MARIO.COM is %%~zF bytes
