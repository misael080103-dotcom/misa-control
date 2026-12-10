@echo off
rem Abre o instalador do Misa Control (janela com o passo a passo)
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0arquivos\Instalador.ps1"
