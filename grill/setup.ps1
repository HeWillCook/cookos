# Installs, checks or removes the CookOS look and configs on the Grill. Run it with `cook setup`.
#   Everything replaced is kept: Windows settings in %LOCALAPPDATA%\CookOS\before, files beside the original.
param([switch]$Check, [switch]$Undo)
foreach ($a in $args) { if ($a -eq '--check') { $Check = $true } elseif ($a -eq '--undo') { $Undo = $true } else { throw "Unknown option: $a" } }
. "$PSScriptRoot\env.ps1"
$Before = "$CookLocal\before"
$script:Issues = 0
function Say([string]$State, [string]$What, [string]$Where) { '  {0,-8} {1,-18} {2}' -f $State, $What, $Where }

Add-Type -Namespace CookOS -Name Win -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool SystemParametersInfo(int a, int b, string c, int d);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr SendMessageTimeout(IntPtr w, int m, IntPtr p, string l, int f, int t, out IntPtr r);
[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResource(string f);
'@
function Send-Changed([string]$What) {
    $r = [IntPtr]::Zero
    [CookOS.Win]::SendMessageTimeout([IntPtr]0xffff, 0x1a, [IntPtr]::Zero, $What, 2, 1000, [ref]$r) | Out-Null
}
function Set-Wallpaper([string]$Path) { [CookOS.Win]::SystemParametersInfo(20, 0, $Path, 3) | Out-Null }

# --- Files -------------------------------------------------------------------
$Documents = [Environment]::GetFolderPath('MyDocuments')
$Terminal = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
$Slash = $CookRoot.Replace('\', '/')
$Btop = Get-Command btop4win -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source
$Files = [ordered]@{
    'shell profile' = "$Documents\PowerShell\Microsoft.PowerShell_profile.ps1", { ". `"$CookRoot\grill\profile.ps1`"`n" }
    'cook command'  = "$HOME\.local\bin\cook.cmd", { "@pwsh -NoLogo -NoProfile -File `"$CookRoot\grill\cook.ps1`" %*`r`n" }
    'psmux'         = "$HOME\.psmux.conf", { (@('grill/psmux.conf', 'tmux/navigation.conf', 'terminal/forge/tmux.conf', 'grill/psmux-keys.conf') | ForEach-Object { "source-file `"$Slash/$_`"`n" }) -join '' }
    'terminal'      = $Terminal, { (Get-Content "$PSScriptRoot\terminal.json" -Raw).Replace('__ROOT__', $CookRoot.Replace('\', '\\')) }
    'eza theme'     = "$CookLocal\eza\theme.yml", { Get-Content "$CookRoot\terminal\forge\eza-theme.yml" -Raw }
    'yazi settings' = "$CookLocal\yazi\yazi.toml", { (Get-Content "$CookRoot\terminal\yazi\yazi.toml" -Raw).Replace('for = "unix"', 'for = "windows"') }
    'yazi theme'    = "$CookLocal\yazi\theme.toml", { Get-Content "$CookRoot\terminal\yazi\theme.toml" -Raw }
    'yazi keys'     = "$CookLocal\yazi\keymap.toml", { Get-Content "$PSScriptRoot\yazi-keymap.toml" -Raw }
}
if ($Btop) {
    $BtopConf = "$(Split-Path $Btop)\btop.conf"
    $Files['btop settings'] = $BtopConf, { (Get-Content $BtopConf -Raw) -replace '(?m)^color_theme = .*?(\r?)$', 'color_theme = "forge"$1' -replace '(?m)^theme_background = .*?(\r?)$', 'theme_background = False$1' -replace '(?m)^vim_keys = .*?(\r?)$', 'vim_keys = True$1' -replace '(?m)^rounded_corners = .*?(\r?)$', 'rounded_corners = True$1' }
    $Files['btop theme'] = "$(Split-Path $Btop)\themes\forge.theme", { Get-Content "$CookRoot\terminal\forge\btop.theme" -Raw }
}

function Test-Same([string]$Path, [string]$Want) {
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    $have = Get-Content -LiteralPath $Path -Raw
    if ($Path -eq $Terminal) {
        # Windows Terminal adds its own profiles to this file. Only our part matters.
        try { $h = $have | ConvertFrom-Json; $w = $Want | ConvertFrom-Json } catch { return $false }
        return $h.defaultProfile -eq $w.defaultProfile -and $h.theme -eq $w.theme
    }
    ($have -replace "`r") -ceq ($Want -replace "`r")
}

function Sync-Files {
    foreach ($name in $Files.Keys) {
        $path, $make = $Files[$name]
        $want = & $make
        if (Test-Same $path $want) { Say 'ok' $name $path; continue }
        if ($Check) { $script:Issues = 1; Say $(if (Test-Path -LiteralPath $path) { 'drift' } else { 'missing' }) $name $path; continue }
        New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
        if ((Test-Path -LiteralPath $path) -and -not $path.StartsWith($CookLocal)) {
            $old = "$path.cookos-backup.$(Get-Date -Format yyyyMMdd-HHmmss)"
            Copy-Item -LiteralPath $path $old
            Say 'backup' $name $old
        }
        [IO.File]::WriteAllText($path, $want)
        Say 'wrote' $name $path
    }
}

function Remove-Files {
    foreach ($name in $Files.Keys) {
        $path, $make = $Files[$name]
        if (-not (Test-Same $path (& $make))) { continue }     # Edited since, or not ours.
        Remove-Item -LiteralPath $path
        $old = Get-ChildItem "$path.cookos-backup.*" -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1
        if ($old) { Move-Item -LiteralPath $old.FullName $path }
        Say 'removed' $name $path
    }
}

# --- Neovim ------------------------------------------------------------------
$Nvim = "$env:LOCALAPPDATA\nvim"
# Git on Windows writes this symlink as a text file, which Neovim cannot run. Replace it here only.
# skip-worktree keeps the local copy out of commits, so the Counter keeps its symlink.
$Nav = 'terminal/nvim/after/plugin/cook-navigation.lua'
$NavText = "dofile([[$Slash/tmux/cook-navigation.lua]])`n"
function Sync-Nav {
    $file = "$CookRoot\$Nav"
    if ((Get-Content -LiteralPath $file -Raw) -ceq $NavText -and (git -C $CookRoot ls-files -v $Nav) -clike 'S *') { return Say 'ok' 'neovim panes' $file }
    if ($Check) { $script:Issues = 1; return Say 'drift' 'neovim panes' $file }
    git -C $CookRoot update-index --skip-worktree $Nav
    if ($LASTEXITCODE) { throw "Git could not mark $Nav as local" }
    [IO.File]::WriteAllText($file, $NavText)
    Say 'wrote' 'neovim panes' $file
}
function Remove-Nav {
    if ((git -C $CookRoot ls-files -v $Nav) -cnotlike 'S *') { return }
    git -C $CookRoot update-index --no-skip-worktree $Nav
    git -C $CookRoot checkout -q -- $Nav
    Say 'removed' 'neovim panes' $Nav
}
function Sync-Nvim {
    $item = Get-Item -LiteralPath $Nvim -ErrorAction SilentlyContinue
    if ($item.Target -eq "$CookRoot\terminal\nvim") { return Say 'ok' 'neovim' $Nvim }
    if ($Check) { $script:Issues = 1; return Say 'drift' 'neovim' $Nvim }
    if ($item) {
        $old = "$Nvim.cookos-backup.$(Get-Date -Format yyyyMMdd-HHmmss)"
        Move-Item -LiteralPath $Nvim $old
        Say 'backup' 'neovim' $old
    }
    New-Item -ItemType Junction -Path $Nvim -Target "$CookRoot\terminal\nvim" | Out-Null
    Say 'linked' 'neovim' $Nvim
}
function Remove-Nvim {
    $item = Get-Item -LiteralPath $Nvim -ErrorAction SilentlyContinue
    if ($item.Target -ne "$CookRoot\terminal\nvim") { return }
    $item.Delete()                                             # Removes the link, never the folder it points to.
    $old = Get-ChildItem "$Nvim.cookos-backup.*" -ErrorAction SilentlyContinue | Sort-Object Name | Select-Object -Last 1
    if ($old) { Move-Item -LiteralPath $old.FullName $Nvim }
    Say 'removed' 'neovim' $Nvim
}

# --- Font --------------------------------------------------------------------
$FontKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
$FontFolder = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
$Faces = [ordered]@{ Regular = 'Hack Nerd Font Mono'; Bold = 'Hack Nerd Font Mono Bold'; Italic = 'Hack Nerd Font Mono Italic'; BoldItalic = 'Hack Nerd Font Mono Bold Italic' }
function Sync-Font {
    if (-not ($Faces.Keys | Where-Object { -not (Test-Path "$FontFolder\HackNerdFontMono-$_.ttf") })) { return Say 'ok' 'Hack Nerd Font' $FontFolder }
    if ($Check) { $script:Issues = 1; return Say 'missing' 'Hack Nerd Font' $FontFolder }
    $zip = "$CookLocal\Hack.zip"
    $open = "$CookLocal\Hack"
    $ProgressPreference = 'SilentlyContinue'
    Invoke-WebRequest 'https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/Hack.zip' -OutFile $zip
    $listed = (Invoke-RestMethod 'https://api.github.com/repos/ryanoasis/nerd-fonts/releases/tags/v3.5.1').assets | Where-Object name -eq 'Hack.zip'
    if ($listed.digest -ne "sha256:$((Get-FileHash $zip).Hash.ToLower())") { throw 'The Hack font download does not match its published checksum.' }
    Expand-Archive $zip $open -Force
    New-Item -ItemType Directory -Force $FontFolder | Out-Null
    foreach ($face in $Faces.Keys) {
        $file = "$FontFolder\HackNerdFontMono-$face.ttf"
        Copy-Item "$open\HackNerdFontMono-$face.ttf" $file
        New-ItemProperty $FontKey -Name "$($Faces[$face]) (TrueType)" -Value $file -Force | Out-Null
        [CookOS.Win]::AddFontResource($file) | Out-Null
    }
    Remove-Item $zip, $open -Recurse
    Say 'wrote' 'Hack Nerd Font' $FontFolder
}

# --- Look --------------------------------------------------------------------
$CV = 'HKCU:\Software\Microsoft\Windows\CurrentVersion'
$Desk = 'HKCU:\Control Panel\Desktop'
$Dwm = 'HKCU:\Software\Microsoft\Windows\DWM'
function Get-Dword([byte[]]$b) { [BitConverter]::ToInt32($b, 0) }
# Cobalt #4F8DFF. Windows wants it as R, G, B, A bytes here and as B, G, R, A for the frame colour.
$Cobalt = Get-Dword (0x4F, 0x8D, 0xFF, 0xFF)
$Frame = Get-Dword (0xFF, 0x8D, 0x4F, 0xC4)
$Shades = [byte[]](0xB8,0xD2,0xFF,0, 0x8F,0xB7,0xFF,0, 0x68,0x9D,0xFF,0, 0x4F,0x8D,0xFF,0, 0x2F,0x6A,0xD6,0, 0x1F,0x4C,0xA0,0, 0x14,0x32,0x6B,0, 0xE8,0x44,0x38,0)
$Look = @(
    , @("$CV\Themes\Personalize", 'AppsUseLightTheme', 'DWord', 0)
    , @("$CV\Themes\Personalize", 'SystemUsesLightTheme', 'DWord', 0)
    , @("$CV\Themes\Personalize", 'EnableTransparency', 'DWord', 1)
    , @("$CV\Themes\Personalize", 'ColorPrevalence', 'DWord', 0)
    , @($Desk, 'AutoColorization', 'DWord', 0)
    , @($Desk, 'WallpaperStyle', 'String', '10')
    , @($Dwm, 'AccentColor', 'DWord', $Cobalt)
    , @($Dwm, 'ColorizationColor', 'DWord', $Frame)
    , @($Dwm, 'ColorizationAfterglow', 'DWord', $Frame)
    , @("$CV\Explorer\Accent", 'AccentColorMenu', 'DWord', $Cobalt)
    , @("$CV\Explorer\Accent", 'StartColorMenu', 'DWord', (Get-Dword (0x2F, 0x6A, 0xD6, 0xFF)))
    , @("$CV\Explorer\Accent", 'AccentPalette', 'Binary', $Shades)
    , @("$CV\Search", 'SearchboxTaskbarMode', 'DWord', 0)
    , @("$CV\Explorer\Advanced", 'ShowTaskViewButton', 'DWord', 0)
)
$Picture = "$CookRoot\counter\Stepped-Steel.png"

function Save-Before {
    New-Item -ItemType Directory -Force $Before | Out-Null
    $keys = [ordered]@{ themes = "$CV\Themes\Personalize"; dwm = $Dwm; desktop = $Desk; accent = "$CV\Explorer\Accent" }
    foreach ($k in $keys.Keys) { if (-not (Test-Path "$Before\$k.reg")) { reg export $keys[$k].Replace('HKCU:', 'HKCU') "$Before\$k.reg" /y | Out-Null } }
    # The exact earlier value of each setting, so undo can also remove what was not there.
    if (-not (Test-Path "$Before\look.json")) {
        $Look | ForEach-Object { @{ key = $_[0]; name = $_[1]; type = $_[2]; value = (Get-ItemProperty $_[0] -ErrorAction SilentlyContinue).($_[1]) } } |
            ConvertTo-Json -Depth 3 | Set-Content "$Before\look.json"
    }
    $now = "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper"
    if (-not (Test-Path "$Before\wallpaper.jpg") -and (Test-Path $now)) { Copy-Item $now "$Before\wallpaper.jpg" }
}
function Sync-Look {
    $off = @($Look | Where-Object {
        $now = (Get-ItemProperty $_[0] -ErrorAction SilentlyContinue).($_[1])
        # Windows reads colours back as unsigned numbers.
        if ($_[2] -eq 'DWord' -and $null -ne $now) { $now = Get-Dword ([BitConverter]::GetBytes([int64]$now)[0..3]) }
        ($now -join ',') -ne ($_[3] -join ',')
    })
    $paper = (Get-ItemProperty $Desk).WallPaper -eq $Picture
    if (-not $off -and $paper) { return Say 'ok' 'Windows look' 'dark, cobalt accent, Stepped Steel' }
    if ($Check) { $script:Issues = 1; return Say 'drift' 'Windows look' "$(($off | ForEach-Object { $_[1] }) -join ', ') $(if (-not $paper) { 'wallpaper' })" }
    Save-Before
    foreach ($l in $off) {
        if (-not (Test-Path $l[0])) { New-Item $l[0] -Force | Out-Null }
        New-ItemProperty $l[0] -Name $l[1] -PropertyType $l[2] -Value $l[3] -Force | Out-Null
    }
    Set-Wallpaper $Picture
    Send-Changed 'ImmersiveColorSet'
    Send-Changed 'TraySettings'
    Say 'wrote' 'Windows look' 'dark, cobalt accent, Stepped Steel'
}
function Undo-Look {
    if (-not (Test-Path "$Before\look.json")) { return }
    foreach ($l in Get-Content "$Before\look.json" -Raw | ConvertFrom-Json) {
        if ($null -eq $l.value) { Remove-ItemProperty $l.key -Name $l.name -ErrorAction SilentlyContinue; continue }
        $value = if ($l.type -eq 'Binary') { [byte[]]$l.value } elseif ($l.type -eq 'DWord') { Get-Dword ([BitConverter]::GetBytes([int64]$l.value)[0..3]) } else { $l.value }
        New-ItemProperty $l.key -Name $l.name -PropertyType $l.type -Value $value -Force | Out-Null
    }
    if (Test-Path "$Before\wallpaper.jpg") {
        # Use a copy that stays put, because Windows reads the picture again at every sign-in.
        $mine = "$([Environment]::GetFolderPath('MyPictures'))\Wallpaper before CookOS.jpg"
        Copy-Item "$Before\wallpaper.jpg" $mine -Force
        Set-Wallpaper $mine
    }
    Send-Changed 'ImmersiveColorSet'
    Send-Changed 'TraySettings'
    Say 'restored' 'Windows look' $Before
}

# --- Start menu --------------------------------------------------------------
# Two real programs, because Raycast does not list a shortcut that runs a script.
$Apps = [ordered]@{ 'CookOS' = 'Start CookOS. It quits by itself when a game opens.'; 'Stop CookOS' = 'Go back to plain Windows.' }
function Get-Link([string]$Name) { "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\$Name.lnk" }
function Sync-Link {
    if (-not $Check) { & "$PSScriptRoot\build.ps1" | Out-Null }
    $shell = New-Object -ComObject WScript.Shell
    foreach ($name in $Apps.Keys) {
        $link = Get-Link $name; $app = "$CookRoot\local\$name.exe"
        if ((Test-Path $app) -and (Test-Path $link) -and $shell.CreateShortcut($link).TargetPath -eq $app) { Say 'ok' 'Start menu' $name; continue }
        if ($Check) { $script:Issues = 1; Say 'missing' 'Start menu' $name; continue }
        if (Test-Path $link) { Remove-Item $link }     # A new file, so nothing of an older shortcut stays.
        $s = $shell.CreateShortcut($link)
        $s.TargetPath = $app
        $s.WorkingDirectory = $CookRoot
        $s.Description = $Apps[$name]
        $s.Save()
        Say 'wrote' 'Start menu' $name
    }
}

# --- Admin step --------------------------------------------------------------
function Invoke-Admin([string]$With) {
    Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\admin.ps1`" $With -Log `"$CookLocal\admin.log`""
    Get-Content "$CookLocal\admin.log" | ForEach-Object { Say 'admin' '' $_ }
}
function Sync-Admin {
    $caps = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Keyboard Layout').'Scancode Map'
    if ($caps -and (Test-Path "$env:ProgramFiles\glzr.io\GlazeWM\glazewm.exe") -and (Test-Path "$env:ProgramFiles\WizTree\WizTree64.exe")) {
        return Say 'ok' 'Caps Lock key' 'plus GlazeWM and WizTree'
    }
    if ($Check) { $script:Issues = 1; return Say 'missing' 'Caps Lock key' 'or GlazeWM or WizTree' }
    Invoke-Admin ''
}

if ($Undo) {
    & "$PSScriptRoot\cook.ps1" stop
    Remove-Files; Remove-Nvim; Remove-Nav; Undo-Look
    foreach ($name in $Apps.Keys) { if (Test-Path (Get-Link $name)) { Remove-Item (Get-Link $name); Say 'removed' 'Start menu' $name } }
    Invoke-Admin '-Undo'
    '  Installed apps and the font stay. Remove them in Settings if you want.'
} else {
    Sync-Admin; Sync-Font; Sync-Files; Sync-Nav; Sync-Nvim; Sync-Link; Sync-Look
}
exit $script:Issues
