@echo off
chcp 65001 >nul

REM Принудительно запускаем через conhost (классическую консоль), 
REM чтобы Win32 API мог беспрепятственно менять размер окна.
REM %~dp0 гарантирует, что скрипт найдет demo.ps1, откуда бы ты ни запустил батник.

conhost powershell -ExecutionPolicy Bypass -NoProfile -Command "& '%~dp0demo.ps1'; Write-Host ''; Read-Host 'Press Enter to exit...'"