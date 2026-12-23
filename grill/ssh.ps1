# Lets the Counter run GPU jobs here over SSH. Run by hand, as admin:
#   grill\ssh.ps1 -Key <public key file>     install, or replace the key
#   grill\ssh.ps1 -Undo                      take the server, rule and account off again
#
# Only key logins, only over Tailscale, and only as `cook`, an account without admin rights.
param([string]$Key, [switch]$Undo, [string]$Log = "$env:LOCALAPPDATA\CookOS\ssh.log")
$ErrorActionPreference = 'Stop'
$User = 'cook'; $Rule = 'CookOS-SSH-Tailscale'
$Dir = "$env:ProgramData\ssh"; $Keys = "$Dir\cook_authorized_keys"; $Config = "$Dir\sshd_config"
$Hide = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\SpecialAccounts\UserList'
New-Item -ItemType Directory -Force (Split-Path $Log) | Out-Null
Set-Content $Log "$(Get-Date -Format s) started" -Encoding utf8
function Say($text) { Add-Content $Log $text -Encoding utf8; $text }

try {
    if ($Undo) {
        Stop-Service sshd -ErrorAction SilentlyContinue
        Remove-NetFirewallRule -Name $Rule -ErrorAction SilentlyContinue
        Remove-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' | Out-Null
        Remove-Item $Keys, "$env:ProgramFiles\WinGet\Links\blender.cmd" -ErrorAction SilentlyContinue
        if (Get-LocalUser $User -ErrorAction SilentlyContinue) { Remove-LocalUser $User }
        Remove-ItemProperty $Hide -Name $User -ErrorAction SilentlyContinue
        Say "Removed. Job files stay in C:\Users\$User until you delete them."
        Say 'done'; exit 0
    }

    # Windows' own OpenSSH server, so Windows Update keeps it patched.
    if ((Get-WindowsCapability -Online -Name 'OpenSSH.Server*').State -ne 'Installed') {
        Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' | Out-Null
    }
    Say 'server installed'

    if (-not (Get-LocalUser $User -ErrorAction SilentlyContinue)) {
        # Nobody knows this password. The key is the only way in.
        $bytes = New-Object byte[] 48
        [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
        $secret = ConvertTo-SecureString ([Convert]::ToBase64String($bytes) + 'aA1!') -AsPlainText -Force
        New-LocalUser $User -Password $secret -PasswordNeverExpires -AccountNeverExpires -UserMayNotChangePassword -Description 'Runs GPU jobs sent over SSH' | Out-Null
        Add-LocalGroupMember -SID 'S-1-5-32-545' -Member $User
    }
    if (-not (Test-Path $Hide)) { New-Item $Hide -Force | Out-Null }
    New-ItemProperty $Hide -Name $User -PropertyType DWord -Value 0 -Force | Out-Null      # Off the sign-in screen.
    Say 'account ready'

    # The first start writes the host keys and a sample config.
    if (-not (Test-Path "$Dir\ssh_host_ed25519_key.pub")) { Start-Service sshd; Stop-Service sshd }
    if (-not (Test-Path $Keys)) { New-Item -ItemType File $Keys | Out-Null }
    if ($Key) {
        $line = (Get-Content -LiteralPath $Key -Raw).Trim()
        if ($line -notmatch '^ssh-ed25519 [A-Za-z0-9+/=]+( [^\r\n]*)?$') { throw "Not an Ed25519 public key: $Key" }
        Set-Content $Keys $line -Encoding ascii
    }
    icacls $Keys /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' | Out-Null
    if ((Test-Path $Config) -and -not (Test-Path "$Config.before-cookos")) { Copy-Item $Config "$Config.before-cookos" }
    Set-Content $Config -Encoding ascii -Value @(
        '# Written by CookOS, grill/ssh.ps1.'
        "AllowUsers $User"
        'AuthenticationMethods publickey'
        'PubkeyAuthentication yes'
        'PasswordAuthentication no'
        'KbdInteractiveAuthentication no'
        'AuthorizedKeysFile __PROGRAMDATA__/ssh/cook_authorized_keys'
        'AllowAgentForwarding no'
        'AllowTcpForwarding local'
        'MaxAuthTries 3'
        'ClientAliveInterval 30'      # Notice a Mac that vanished, so its job stops too.
        'ClientAliveCountMax 4'
        'Subsystem sftp sftp-server.exe')
    & "$env:WINDIR\System32\OpenSSH\sshd.exe" -t
    if ($LASTEXITCODE) { throw 'sshd rejected the config' }

    # Windows adds a rule that is open to the whole local network. Replace it with Tailscale only.
    Disable-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -ErrorAction SilentlyContinue
    Remove-NetFirewallRule -Name $Rule -ErrorAction SilentlyContinue
    New-NetFirewallRule -Name $Rule -DisplayName 'CookOS SSH (Tailscale only)' -Direction Inbound -Protocol TCP -LocalPort 22 -Action Allow `
        -Profile Any -InterfaceAlias 'Tailscale' -RemoteAddress '100.64.0.0/10', 'fd7a:115c:a1e0::/48' | Out-Null
    Set-Service sshd -StartupType Automatic
    Restart-Service sshd
    Say 'server running'

    # For every account, because `cook` cannot see programs installed only for you.
    # Python too: Windows blocks the folder links uv makes for its own Pythons in SSH sessions.
    foreach ($id in 'Gyan.FFmpeg', 'astral-sh.uv', 'Python.Python.3.12', 'BlenderFoundation.Blender') {
        winget install --id $id -e --source winget --scope machine --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Null
        Say "$id exit $LASTEXITCODE"
        # winget unpacks these as you and keeps those permissions. Take the folder's own instead.
        foreach ($folder in Get-Item "$env:ProgramFiles\WinGet\Packages\${id}_*" -ErrorAction SilentlyContinue) { icacls $folder.FullName /reset /T /C /Q | Out-Null }
    }
    $blender = "$env:ProgramFiles\Blender Foundation"
    if (-not (Get-Item "$blender\*\blender.exe" -ErrorAction SilentlyContinue)) {
        # blender.org refuses some downloads. Use a mirror, and trust only the checksum winget lists.
        $about = winget show --id BlenderFoundation.Blender -e --source winget --accept-source-agreements --disable-interactivity | Out-String
        $path = [regex]::Match($about, 'https://download\.blender\.org/release/(\S+\.msi)').Groups[1].Value
        $sum = [regex]::Match($about, 'SHA256:\s*([0-9a-fA-F]{64})').Groups[1].Value
        if (-not $path -or -not $sum) { throw 'winget did not say where Blender is' }
        $msi = "$env:TEMP\$(Split-Path $path -Leaf)"
        if (-not (Test-Path $msi)) { curl.exe -sSfL -o $msi "https://mirrors.ocf.berkeley.edu/blender/release/$path" }
        if ((Get-FileHash $msi -Algorithm SHA256).Hash -ne $sum) { Remove-Item $msi; throw 'The Blender download does not match its checksum' }
        $done = Start-Process msiexec.exe -Wait -PassThru -ArgumentList "/i `"$msi`" ALLUSERS=1 /qn /norestart"
        Remove-Item $msi
        Say "Blender from a mirror, exit $($done.ExitCode)"
    }
    # `blender` has to work by name over SSH. This folder is already on the PATH.
    $app = Get-Item "$blender\*\blender.exe" | Sort-Object { [version]($_.Directory.Name -replace '[^\d.]') } | Select-Object -Last 1
    Set-Content "$env:ProgramFiles\WinGet\Links\blender.cmd" "@`"$($app.FullName)`" %*" -Encoding ascii
    Restart-Service sshd      # New logins see the new PATH.
    Say 'done'
} catch { Say "FAILED: $_"; exit 1 }
