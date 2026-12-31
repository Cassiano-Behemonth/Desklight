@echo off
rem Abre a janela do setup
start "" /min powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0integrated\scripts\ui.ps1"
