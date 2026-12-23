# Where CookOS keeps things on the Grill. Shared by the shell profile and `cook`.
$CookRoot = Split-Path $PSScriptRoot
$CookLocal = "$env:LOCALAPPDATA\CookOS"

# A window opened before an install still has the old PATH, so read it again.
$env:Path = (@($env:Path, [Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User')) -join ';' -split ';' |
    Where-Object { $_ } | Select-Object -Unique) -join ';'

$env:STARSHIP_CONFIG = "$CookRoot\terminal\forge\starship.toml"
$env:FZF_DEFAULT_OPTS_FILE = "$CookRoot\terminal\forge\fzfrc"
$env:FZF_DEFAULT_OPTS = "--gutter=' '"                     # Newer fzf draws a white edge without this.
$env:LG_CONFIG_FILE = "$CookRoot\terminal\forge\lazygit.yml"
$env:BAT_THEME = 'ansi'
$env:EZA_CONFIG_DIR = "$CookLocal\eza"
$env:YAZI_CONFIG_HOME = "$CookLocal\yazi"
if (Test-Path "$env:ProgramFiles\Git\usr\bin\file.exe") { $env:YAZI_FILE_ONE = "$env:ProgramFiles\Git\usr\bin\file.exe" }
$env:EDITOR = 'nvim'
