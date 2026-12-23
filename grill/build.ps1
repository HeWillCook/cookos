# Builds the bar and the two CookOS apps with the C# compiler that ships in Windows. Skips what has not changed.
$root = Split-Path $PSScriptRoot
$exe = "$root\local\CookBar.exe"
$net = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
New-Item -ItemType Directory -Force "$root\local" | Out-Null

# Raycast and the Start menu list these. An app that is open right now cannot be replaced, so leave it.
foreach ($app in "$root\local\CookOS.exe", "$root\local\Stop CookOS.exe") {
    if ((Test-Path $app) -and (Get-Item $app).LastWriteTime -ge (Get-Item "$PSScriptRoot\launcher.cs").LastWriteTime) { continue }
    if (Get-Process ([IO.Path]::GetFileNameWithoutExtension($app)) -ErrorAction SilentlyContinue) { continue }
    $log = & "$net\csc.exe" /nologo /utf8output /target:winexe /optimize+ /platform:x64 "/win32icon:$root\brand\exports\favicon.ico" "/out:$app" "/r:$net\System.Windows.Forms.dll" "$PSScriptRoot\launcher.cs"
    if ($LASTEXITCODE) { throw ($log -join "`n") }
}

$source = Get-ChildItem "$PSScriptRoot\bar\*.cs"
if ((Test-Path $exe) -and -not ($source | Where-Object LastWriteTime -gt (Get-Item $exe).LastWriteTime)) { return $exe }
$refs = 'WPF\PresentationCore.dll','WPF\PresentationFramework.dll','WPF\WindowsBase.dll','System.Xaml.dll','System.Drawing.dll',
        'System.Windows.Forms.dll','System.Web.Extensions.dll','System.Management.dll' | ForEach-Object { "/r:$net\$_" }
$log = & "$net\csc.exe" /nologo /utf8output /target:winexe /optimize+ /platform:x64 "/win32icon:$root\brand\exports\favicon.ico" "/out:$exe" $refs $source.FullName
if ($LASTEXITCODE) { throw ($log -join "`n") }
$exe
