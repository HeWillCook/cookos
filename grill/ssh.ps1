# Lets the Counter and Oven run GPU jobs here over SSH. Run by hand, as admin:
#   grill\ssh.ps1 -Key <public key file>     install, or replace the Counter's key
#   grill\ssh.ps1 -OvenKey '<public key>' -OvenAddress <Oven's Tailscale IPv4>
#                                            let Oven in too, or replace its key
#   grill\ssh.ps1                            build it all again with the keys it has
#   grill\ssh.ps1 -Undo                      take the server, rules and accounts off again
#
# Only key logins, only over Tailscale, and only as accounts without admin rights: `cook` for the
# Counter and `oven` for Oven. Oven's agents run with nobody watching and nothing holds them back there, so
# `oven` is shut in much further here:
#   - everything it starts runs at low integrity (grill\low.cs), which can change nothing outside its own folder
#     and the hidden desktop of its own login (grill\desk.cs)
#   - it can connect to the internet, and to nothing at home, on the tailnet or on this PC (grill\walls.cs)
#   - it cannot open the folders that every other account can
# Run this again after adding a folder straight on a drive.
param([string]$Key, [string]$OvenKey, [string]$OvenAddress, [switch]$Undo, [string]$Log = "$env:LOCALAPPDATA\CookOS\ssh.log")
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSEdition -eq 'Core') {
    # PowerShell 7 cannot ask Windows about its own parts: "Class not registered". The one built into Windows can.
    $with = @(foreach ($name in $PSBoundParameters.Keys) { "-$name"; if ($name -ne 'Undo') { $PSBoundParameters[$name] } })
    & "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath @with
    exit $LASTEXITCODE
}
$User = 'cook'; $Rule = 'CookOS-SSH-Tailscale'
$Dir = "$env:ProgramData\ssh"; $Keys = "$Dir\cook_authorized_keys"; $Config = "$Dir\sshd_config"
$Hide = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\SpecialAccounts\UserList'
$Oven = 'oven'; $OvenRule = 'CookOS-Oven-Walls'; $OvenKeys = "$Dir\oven_authorized_keys"
$OvenNext = "$OvenKeys.next"                    # The key while the walls go up. sshd does not read this one.
$Base = "$env:ProgramData\CookOS"              # Only admins change this folder. Its subfolders say who else may.
$Shared = "$Base\jobs"                          # One job lock for both accounts. bin/cook-grill looks here.
$OvenHome = "$Base\oven"; $Low = "$Base\bin\low.exe"; $Desk = "$Base\bin\desk.exe"
# Where `oven` may not connect: the home network, the tailnet and IPv6. The internet over IPv4 stays open.
$Walls = '10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16', '169.254.0.0/16', '100.64.0.0/10', '224.0.0.0/4', '255.255.255.255',
         '2000::/3', 'fc00::/7', 'fe80::/10', 'ff00::/8'
New-Item -ItemType Directory -Force (Split-Path $Log) | Out-Null
Set-Content $Log "$(Get-Date -Format s) started" -Encoding utf8
function Say($text) { Add-Content $Log $text -Encoding utf8; $text }

function Add-Runner($name, $about) {
    if (-not (Get-LocalUser $name -ErrorAction SilentlyContinue)) {
        # Nobody knows this password. The key is the only way in.
        $bytes = New-Object byte[] 48
        [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
        $secret = ConvertTo-SecureString ([Convert]::ToBase64String($bytes) + 'aA1!') -AsPlainText -Force
        New-LocalUser $name -Password $secret -PasswordNeverExpires -AccountNeverExpires -UserMayNotChangePassword -Description $about | Out-Null
        Add-LocalGroupMember -SID 'S-1-5-32-545' -Member $name
    }
    if (-not (Test-Path $Hide)) { New-Item $Hide -Force | Out-Null }
    New-ItemProperty $Hide -Name $name -PropertyType DWord -Value 0 -Force | Out-Null      # Off the sign-in screen.
}

# The account's security descriptor, as the filtering platform wants it.
function Get-AccountBytes($sid) {
    $descriptor = New-Object Security.AccessControl.RawSecurityDescriptor "O:LSD:(A;;CC;;;$sid)"
    $bytes = New-Object byte[] $descriptor.BinaryLength
    $descriptor.GetBinaryForm($bytes, 0)
    , $bytes
}

function Read-Key($line) {
    $line = $line.Trim()
    if ($line -notmatch '^ssh-ed25519 [A-Za-z0-9+/=]+( [^\r\n]*)?$') { throw "Not an Ed25519 public key: $line" }
    $line
}

# Folders made straight on a drive are open to every account, unlike the ones Windows made.
function Get-OpenFolders {
    $windows = 'Windows', 'Program Files', 'Program Files (x86)', 'ProgramData', 'Users'
    foreach ($drive in [IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady }) {
        Get-ChildItem -LiteralPath $drive.Name -Directory -Force -ErrorAction SilentlyContinue | Where-Object {
            -not ($_.Attributes -band [IO.FileAttributes]'System, ReparsePoint') -and
            -not ($drive.Name -eq "$env:SystemDrive\" -and $windows -contains $_.Name)
        }
    }
}

try {
    if ($Undo) {
        Stop-Service sshd -ErrorAction SilentlyContinue
        Remove-NetFirewallRule -Name $Rule, $OvenRule -ErrorAction SilentlyContinue
        Add-Type -Path "$PSScriptRoot\walls.cs"
        [CookOS.Walls]::Remove()
        if (Get-LocalUser $Oven -ErrorAction SilentlyContinue) {
            $sid = (Get-LocalUser $Oven).SID.Value
            foreach ($folder in Get-OpenFolders) { icacls $folder.FullName /remove:d "*$sid" /C /Q | Out-Null }
            Remove-LocalUser $Oven
        }
        Remove-ItemProperty $Hide -Name $Oven -ErrorAction SilentlyContinue
        Remove-Item $OvenKeys, $OvenNext -ErrorAction SilentlyContinue
        Remove-Item $Base -Recurse -Force -ErrorAction SilentlyContinue
        Remove-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' | Out-Null
        Remove-Item $Keys, "$env:ProgramFiles\WinGet\Links\blender.cmd" -ErrorAction SilentlyContinue
        if (Get-LocalUser $User -ErrorAction SilentlyContinue) { Remove-LocalUser $User }
        Remove-ItemProperty $Hide -Name $User -ErrorAction SilentlyContinue
        Say "Removed. Job files stay in C:\Users\$User and C:\Users\$Oven until you delete them."
        Say 'done'; exit 0
    }

    # Windows' own OpenSSH server, so Windows Update keeps it patched.
    if ((Get-WindowsCapability -Online -Name 'OpenSSH.Server*').State -ne 'Installed') {
        Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' | Out-Null
    }
    Say 'server installed'

    Add-Runner $User 'Runs GPU jobs sent over SSH'
    Say 'account ready'

    # The first start writes the host keys and a sample config.
    if (-not (Test-Path "$Dir\ssh_host_ed25519_key.pub")) { Start-Service sshd; Stop-Service sshd }
    if (-not (Test-Path $Keys)) { New-Item -ItemType File $Keys | Out-Null }
    if ($Key) { Set-Content $Keys (Read-Key (Get-Content -LiteralPath $Key -Raw)) -Encoding ascii }
    icacls $Keys /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' | Out-Null

    if (-not $OvenKey) {
        foreach ($file in $OvenNext, $OvenKeys) {
            if ((Test-Path $file) -and (Get-Content -LiteralPath $file -Raw) -match 'from="([\d.]+)" (ssh-ed25519 .+)') {
                $OvenAddress, $OvenKey = $Matches[1], $Matches[2]; break
            }
        }
    }
    if ($OvenKey) {
        $line = Read-Key $OvenKey
        if ($OvenAddress -notmatch '^100\.\d{1,3}\.\d{1,3}\.\d{1,3}$') { throw "-OvenAddress is Oven's Tailscale address, from: tailscale ip -4" }
        Set-Content $OvenNext "restrict,from=`"$OvenAddress`" $line" -Encoding ascii
        icacls $OvenNext /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' | Out-Null
        Remove-Item $OvenKeys -ErrorAction SilentlyContinue      # Nobody gets in until every wall below is up.
        Add-Runner $Oven 'Runs GPU jobs sent from Oven'
        $sid = (Get-LocalUser $Oven).SID.Value

        # Home and the tailnet, in Windows Firewall.
        if (Get-NetFirewallProfile | Where-Object { "$($_.Enabled)" -ne 'True' }) { throw "Windows Firewall is off, so it cannot keep $Oven in" }
        Remove-NetFirewallRule -Name $OvenRule -ErrorAction SilentlyContinue
        New-NetFirewallRule -Name $OvenRule -DisplayName 'CookOS: oven cannot reach home or the tailnet' -Direction Outbound -Action Block `
            -Profile Any -LocalUser "D:(A;;CC;;;$sid)" -RemoteAddress $Walls | Out-Null
        # The same again underneath it, with this PC itself, which the firewall leaves open.
        Add-Type -Path "$PSScriptRoot\walls.cs"
        $near = @('127.0.0.0/8', '0.0.0.0/8') + ($Walls | Where-Object { $_ -notmatch ':' })
        [CookOS.Walls]::Add((Get-AccountBytes $sid), [string[]]$near)
        Say 'network walls up'

        foreach ($folder in Get-OpenFolders) {
            icacls $folder.FullName /deny "*${sid}:(OI)(CI)F" /C /Q | Out-Null
            Say "$Oven kept out of $($folder.FullName), exit $LASTEXITCODE"
        }

        New-Item -ItemType Directory -Force $Shared, $OvenHome, (Split-Path $Low) | Out-Null
        $admins = @('*S-1-5-32-544:(OI)(CI)F', '*S-1-5-18:(OI)(CI)F')
        icacls $Base /inheritance:r /grant:r ($admins + '*S-1-5-32-545:(OI)(CI)RX') | Out-Null
        # Both accounts may write files for the lock, and neither may remove or replace the folder.
        $grants = $admins
        foreach ($runner in (Get-LocalUser $User).SID.Value, $sid) { $grants += "*${runner}:(RX,WD)", "*${runner}:(OI)(IO)M" }
        icacls $Shared /inheritance:r /grant:r $grants | Out-Null
        Remove-Item "$Shared\lock" -ErrorAction SilentlyContinue      # A new one gets the label below.
        # Oven's own folder, the one place it can change anything.
        icacls $OvenHome /inheritance:r /grant:r ($admins + "*${sid}:(RX,WD,AD)" + "*${sid}:(OI)(CI)(IO)M") | Out-Null
        foreach ($folder in $Shared, $OvenHome) {
            icacls $folder /setintegritylevel '(OI)(CI)L' | Out-Null
            if ($LASTEXITCODE) { throw "Could not label $folder low" }
        }

        # A program labelled low starts at low integrity, and so does everything it starts.
        foreach ($program in $Low, $Desk) {
            $source = [IO.Path]::GetFileNameWithoutExtension($program) + '.cs'
            & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:exe "/out:$program" "$PSScriptRoot\$source"
            if ($LASTEXITCODE) { throw "Could not build $source" }
        }
        icacls $Low /setintegritylevel L | Out-Null
        if ($LASTEXITCODE) { throw 'Could not label low.exe' }
        Say 'sandbox ready'

        Move-Item $OvenNext $OvenKeys
        Say "$Oven ready"
    }
    $both = Test-Path $OvenKeys
    if ((Test-Path $Config) -and -not (Test-Path "$Config.before-cookos")) { Copy-Item $Config "$Config.before-cookos" }
    $settings = @(
        '# Written by CookOS, grill/ssh.ps1.'
        $(if ($both) { "AllowUsers $User $Oven" } else { "AllowUsers $User" })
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
    if ($both) {
        $settings += "Match User $Oven", '    AuthorizedKeysFile __PROGRAMDATA__/ssh/oven_authorized_keys',
                     "    ForceCommand $Desk $OvenHome",    # Whatever it asks for, it gets it at low integrity, through low.exe.
                     '    AllowTcpForwarding no', '    AllowStreamLocalForwarding no', '    PermitTunnel no', '    PermitTTY no'
    }
    Set-Content $Config -Encoding ascii -Value $settings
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
} catch { Say "FAILED at line $($_.InvocationInfo.ScriptLineNumber): $_"; exit 1 }
