@echo off
nasm -f bin src\mario.asm -o MARIO.COM -i src\
if errorlevel 1 (echo BUILD FAILED) else (echo OK: MARIO.COM built)
