# `cook` on the Grill. The PC version of bin/cook.
$Command, $Rest = $args
$Rest = @($Rest | Where-Object { $null -ne $_ })
. "$PSScriptRoot\env.ps1"
$Bar = "$CookRoot\local\CookBar.exe"
$BarLog = "$CookLocal\bar.log"

function Show-Help {
@'
CookOS on the Grill

  cook start              Tiling, bar and shortcuts. Quits by itself when a game opens
  cook stop               Put everything back to plain Windows
  cook setup [--check]    Install or verify the theme and configs
  cook setup --undo       Take the theme and configs off again
  cook update             Bring CookOS up to date here
  cook project [folder]   Pick or resume a project
  cook git [folder]       Review a repository
  cook files [folder]     Browse files
  cook storage            Map what fills the disk
  cook voice [last]       Open your voice notes, or print the newest path
  cook status [--json]    Show The Pass (host, disk, memory, Tailscale, sessions)
  cook doctor             Check that every tool is here
  cook keys               Show everyday keyboard shortcuts
'@
}

function Show-Keys {
@'
CookOS  /  Keyboard shortcuts

  Grill      Caps Lock + 1–9   Visit workspace 1–9
             Caps Lock + O     Go to the other screen (add Shift to bring the window)
             Caps Lock + S     Swap what the two screens show
             Caps Lock + V     Record a voice note (tap Esc to save and copy)
             Caps Lock + /     Show the shortcut keyboard

  tmux       Alt + 1–9     Jump to window 1–9
             Alt + G       Review this repository
             Alt + P       Switch projects
             Ctrl + h/l    Move left or right

  Shell      Ctrl + R      Search history
             Ctrl + T      Insert a path
             Alt + C       Jump to a folder

  Neovim     Space j       Reveal current file
             Space sg      Search project text
             Space gp      Preview a Git change
'@
}

function Test-Running { [bool](Get-Process CookBar -ErrorAction SilentlyContinue) }

function Invoke-Bar([string[]]$With) {
    # A windowed program returns at once, so wait for its exit code.
    (Start-Process $Bar -ArgumentList $With -PassThru -Wait -WindowStyle Hidden).ExitCode
}

function Start-Cook {
    $glaze = "$env:ProgramFiles\glzr.io\GlazeWM\glazewm.exe"
    if (-not (Test-Path $glaze)) { throw 'GlazeWM is not installed. Run cook setup.' }
    if (Test-Running) {
        & "$env:ProgramFiles\glzr.io\GlazeWM\cli\glazewm.exe" command wm-reload-config | Out-Null
        return 'CookOS is already running. Reloaded its settings.'
    }
    & "$PSScriptRoot\build.ps1" | Out-Null
    if (Invoke-Bar '--game') { return 'A game or its anti-cheat is open. CookOS stays off until you close it.' }
    Start-Process $Bar -ArgumentList '--run', "`"$glaze`"", "`"$CookRoot`""
    foreach ($i in 1..60) {
        Start-Sleep -Milliseconds 250
        if (-not (Test-Running)) { break }
        if ((Test-Path $BarLog) -and (Get-Content $BarLog -Tail 1) -match 'Started') {
            $ray = Get-StartApps | Where-Object Name -eq 'Raycast' | Select-Object -First 1
            if ($ray -and -not (Get-Process Raycast -ErrorAction SilentlyContinue)) { Start-Process "shell:AppsFolder\$($ray.AppID)" }
            return 'CookOS is running. It quits by itself when a game opens.'
        }
    }
    throw "CookOS did not start. Last lines of ${BarLog}:`n$((Get-Content $BarLog -Tail 5) -join "`n")"
}

function Stop-Cook {
    $on = Test-Running
    if (Test-Path $Bar) { Invoke-Bar '--stop' | Out-Null }      # Also tidies up after a crash.
    if (-not $on) { return 'CookOS is not running.' }
    foreach ($i in 1..40) { if (-not (Test-Running)) { return 'CookOS is off. Windows is back to normal.' }; Start-Sleep -Milliseconds 250 }
    throw 'CookOS did not close. See ' + $BarLog
}

function Update-Cook {
    $branch = git -C $CookRoot branch --show-current
    if ($branch -ne 'main') { throw "$CookRoot is on '$branch', not main. Nothing was changed." }
    $was = git -C $CookRoot rev-parse HEAD
    git -C $CookRoot pull --quiet --ff-only
    if ($LASTEXITCODE) { throw 'Could not update. Nothing was changed.' }
    if ((git -C $CookRoot rev-parse HEAD) -eq $was) { return 'Already up to date.' }
    git -C $CookRoot log --first-parent --format='  - %b' "$was..HEAD" | Where-Object { $_ -match '^  - .' }
    # The bar cannot be replaced while it runs. Call the new script, not this one, which was read before the update.
    if (Test-Running) { & "$PSScriptRoot\cook.ps1" stop; & "$PSScriptRoot\cook.ps1" start }
    'Updated. See if there are new settings with: cook setup --check'
}

function Get-Projects {
    $sessions = psmux list-sessions -F '#{@cook_project}' 2>$null
    @(Get-ChildItem "$HOME\projects", "$HOME\Developer" -Directory -ErrorAction SilentlyContinue | ForEach-Object FullName) + $CookRoot + $sessions |
        Where-Object { $_ } | Select-Object -Unique
}

function Select-Project([string]$Prompt) {
    [string[]]$look = if ($env:COOK_POPUP -eq '1') { '--border=none', '--height=100%' } else { , '--header=On grill' }
    Get-Projects | fzf --no-multi "--prompt=$Prompt › " @look
}

function Open-Project([string]$Folder) {
    if (-not $Folder) { $Folder = Select-Project 'Project' }
    if (-not $Folder) { return }
    $dir = (Resolve-Path -LiteralPath $Folder -ErrorAction Stop).ProviderPath.TrimEnd('\')
    # Reuse only a session tagged with this folder, whatever it is called.
    $name = psmux list-sessions -F '#{session_name}|#{@cook_project}' 2>$null |
        Where-Object { ($_ -split '\|', 2)[1] -eq $dir } | ForEach-Object { ($_ -split '\|', 2)[0] } | Select-Object -First 1
    if (-not $name) {
        $base = $name = (Split-Path $dir -Leaf) -replace '[^a-zA-Z0-9_-]', '-'
        for ($i = 2; $true; $i++) {
            psmux has-session -t "=$name" 2>$null
            if ($LASTEXITCODE) { break }
            $name = "$base-$i"
        }
        # psmux warns about five tmux colours it does not have. They change nothing here.
        psmux new-session -d -s $name -c $dir 2>$null
        if ($LASTEXITCODE) { throw "psmux could not start a session in $dir" }
        psmux set-option -t $name '@cook_project' $dir
    }
    # switch-client does nothing in psmux 3.4.0, and a popup takes everything it started down with it.
    # So a pane or popup only leaves a note. The `cook project` that owns the window sees it and moves over.
    if ($env:TMUX -or $env:COOK_POPUP -eq '1') {
        $here = $env:PSMUX_SESSION   # Asking psmux names the newest session, not this one.
        if ($here -ne $name) { Set-Content -LiteralPath "$CookLocal\next-$here.txt" $name }
        return
    }
    while ($name) {
        $note = "$CookLocal\next-$name.txt"
        Remove-Item -LiteralPath $note -ErrorAction SilentlyContinue
        $client = Start-Process psmux -ArgumentList "attach-session -t `"$name`"" -NoNewWindow -PassThru
        $next = $null
        while (-not $client.WaitForExit(200)) {
            if ($next -or -not (Test-Path -LiteralPath $note)) { continue }
            Start-Sleep -Milliseconds 300   # Let the popup close. psmux ignores a detach under it.
            $next = Get-Content -LiteralPath $note
            psmux detach-client -s $name
        }
        $name = $next
        Remove-Item -LiteralPath $note -ErrorAction SilentlyContinue
    }
}

function Open-Git([string]$Folder) {
    if ($env:COOK_POPUP -eq '1') {
        # Open the repository under the focused pane, including linked worktrees.
        $Folder = psmux display-message -t $env:PSMUX_SESSION -p '#{pane_current_path}'
        git -C $Folder rev-parse --show-toplevel 2>$null | Out-Null
        if ($LASTEXITCODE) { Write-Host 'No Git repository in this pane'; Start-Sleep 1; return }
    }
    if (-not $Folder) { $Folder = Select-Project 'Git' }
    if ($Folder) { lazygit --path $Folder status }
}

function Open-Window([string]$Title, [string[]]$With) {
    # Terminals live on workspace 3, so go there first and be looking at the window when it opens.
    if (Test-Running) { & "$env:ProgramFiles\glzr.io\GlazeWM\cli\glazewm.exe" command focus --workspace 3 | Out-Null }
    Start-Process wt.exe -ArgumentList "-w new new-tab -p CookOS --title `"$Title`" pwsh -NoLogo -NoProfile -File `"$PSCommandPath`" $($With -join ' ')"
}

function Get-Status {
    $os = Get-CimInstance Win32_OperatingSystem
    $disk = Get-PSDrive ($env:SystemDrive[0])
    $peers = @(if (Get-Command tailscale -ErrorAction SilentlyContinue) {
        $net = tailscale status --json 2>$null | ConvertFrom-Json
        $net.Peer.PSObject.Properties.Value | Where-Object HostName | ForEach-Object {
            [pscustomobject]@{ name = $_.HostName; online = [bool]$_.Online }
        }
    })
    [pscustomobject]@{
        host = 'grill'
        cookos = if (Test-Running) { 'running' } else { 'off' }
        uptime_hours = [math]::Round(((Get-Date) - $os.LastBootUpTime).TotalHours, 1)
        disk_free_gb = [math]::Round($disk.Free / 1GB)
        disk_used_percent = [math]::Round(100 * $disk.Used / ($disk.Used + $disk.Free))
        memory_free_percent = [math]::Round(100 * $os.FreePhysicalMemory / $os.TotalVisibleMemorySize)
        tailscale = $peers
        sessions = @(psmux list-sessions -F '#{session_name}' 2>$null)
    }
}

function Show-Status {
    $s = Get-Status
    if ($Rest -contains '--json') { return $s | ConvertTo-Json -Depth 4 }
    $lamp = { param($ok) if ($ok) { "`e[38;2;95;194;149m●`e[0m" } else { "`e[38;2;240;184;74m●`e[0m" } }
    "`e[1mThe Pass`e[0m  /  grill"
    ''
    "  $(& $lamp ($s.disk_used_percent -lt 85)) Disk       $($s.disk_free_gb) GB free, $($s.disk_used_percent)% used"
    "  $(& $lamp ($s.memory_free_percent -gt 10)) Memory     $($s.memory_free_percent)% free"
    "  $(& $lamp ($s.cookos -eq 'running')) CookOS     $($s.cookos)"
    foreach ($p in $s.tailscale) { "  $(& $lamp $p.online) Tailscale  $($p.name) $(if ($p.online) { 'online' } else { 'offline' })" }
    "    Sessions   $(if ($s.sessions) { $s.sessions -join ', ' } else { 'none' })"
}

function Test-Tools {
    $missing = 0
    foreach ($t in 'git', 'ssh', 'pwsh', 'psmux', 'nvim', 'fzf', 'fd', 'rg', 'bat', 'eza', 'zoxide', 'starship', 'yazi', 'lazygit', 'btop4win', 'tailscale', 'wt') {
        $at = Get-Command $t -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($at) { '  ok       {0,-10} {1}' -f $t, $at.Source } else { $missing = 1; "  missing  $t" }
    }
    foreach ($f in "$env:ProgramFiles\glzr.io\GlazeWM\glazewm.exe", "$env:ProgramFiles\WizTree\WizTree64.exe") {
        if (Test-Path $f) { '  ok       {0,-10} {1}' -f (Split-Path $f -LeafBase), $f } else { $missing = 1; "  missing  $f" }
    }
    $script:Code = $missing
}

$Code = 0
try {
    switch ($Command) {
        { $_ -in 'start', 'workspaces', 'bar' } { Start-Cook }
        'stop' { Stop-Cook }
        'setup' { & "$PSScriptRoot\setup.ps1" @Rest; $Code = $LASTEXITCODE }
        'update' { Update-Cook }
        'project' { Open-Project $Rest[0] }
        'git' { Open-Git $Rest[0] }
        'popup' {
            # Alt+P and Alt+G in psmux. The popup already draws a frame.
            $env:COOK_POPUP = '1'
            if ($Rest[0] -eq 'git') { Open-Git } else { Open-Project }
        }
        'files' { yazi $(if ($Rest) { $Rest[0] } else { $HOME }) }
        { $_ -in 'storage', 'disk' } { Start-Process "$env:ProgramFiles\WizTree\WizTree64.exe" }
        'voice' {
            $notes = "$([Environment]::GetFolderPath('MyDocuments'))\Voice2File"
            New-Item -ItemType Directory -Force $notes | Out-Null
            if ($Rest -contains 'last') { Get-ChildItem $notes -File | Sort-Object LastWriteTime | Select-Object -Last 1 -ExpandProperty FullName }
            else { Invoke-Item $notes }
        }
        'status' { Show-Status }
        'doctor' { Test-Tools }
        'keys' { Show-Keys }
        'open' {
            # The Control Center uses this. Each choice gets its own window.
            switch ($Rest[0]) {
                'project' { Open-Window 'Projects' 'project' }
                'files' { Open-Window 'Files' 'files' }
                'git' { Open-Window 'Git' 'git' }
                'disk' { Start-Process "$env:ProgramFiles\WizTree\WizTree64.exe" }
                default { throw "Unknown: open $($Rest[0])" }
            }
        }
        { $_ -in $null, 'help', '-h', '--help' } { Show-Help }
        default { Show-Help; $Code = 2 }
    }
} catch {
    Write-Host "cook: $($_.Exception.Message)" -ForegroundColor Red
    $Code = 1
}
if ($MyInvocation.InvocationName -ne '&') { exit $Code }
$global:LASTEXITCODE = $Code
