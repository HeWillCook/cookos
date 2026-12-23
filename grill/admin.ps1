# The only part of the Grill setup that needs admin rights. cook setup runs it.
#   Caps Lock becomes F24 through Windows' own keyboard table (no driver, no running program).
#   GlazeWM (tiling) and WizTree (disk map) install for the whole machine.
param([switch]$Undo, [string]$Log = "$env:LOCALAPPDATA\CookOS\admin.log")
$key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Keyboard Layout'
New-Item -ItemType Directory -Force (Split-Path $Log) | Out-Null
$out = @()

if ($Undo) {
    Remove-ItemProperty $key -Name 'Scancode Map' -ErrorAction SilentlyContinue
    $out += 'Caps Lock is a normal Caps Lock again after a restart'
} else {
    # Header (8 bytes), entry count, F24 (0x76) <- Caps Lock (0x3A), terminator
    $caps = [byte[]](0,0,0,0, 0,0,0,0, 2,0,0,0, 0x76,0,0x3A,0, 0,0,0,0)
    $now = (Get-ItemProperty $key).'Scancode Map'
    if ($now -and (($now -join ',') -ne ($caps -join ','))) {
        $out += 'Another key map is already set. Left it alone'
    } else {
        New-ItemProperty $key -Name 'Scancode Map' -PropertyType Binary -Value $caps -Force | Out-Null
        $out += 'Caps Lock becomes the CookOS key after a restart'
    }
    foreach ($id in 'glzr-io.glazewm', 'AntibodySoftware.WizTree') {
        winget install --id $id -e --source winget --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Null
        $out += "$id exit $LASTEXITCODE"
    }
}
$out | Out-File $Log -Encoding utf8
