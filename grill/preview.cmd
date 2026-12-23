@echo off
rem Shows a folder's contents or a file in the fzf preview.
if exist "%~1\" (eza --all --icons --group-directories-first --color=always "%~1") else (bat --color=always --style=numbers --line-range=:300 "%~1")
