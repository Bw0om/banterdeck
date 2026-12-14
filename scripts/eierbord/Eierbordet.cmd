@echo off
rem Starter eierbordet og apner det i nettleseren. Lukk vinduet for aa stoppe det.
cd /d "%~dp0"
title Eierbordet
node server.mjs
pause
