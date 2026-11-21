@echo off
rem Build, then start DOSBox with the project folder mounted as C:
call build.bat
if errorlevel 1 exit /b 1
dosbox -conf dosbox-mario.conf
