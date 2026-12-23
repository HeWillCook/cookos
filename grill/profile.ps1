# CookOS shell for PowerShell 7. The PC version of terminal/fzf.zsh and terminal/yazi.zsh.
. "$PSScriptRoot\env.ps1"
function cook { & "$PSScriptRoot\cook.ps1" @args }

# Scripts and agents get the settings above and nothing else.
if ([Console]::IsOutputRedirected -or [Console]::IsInputRedirected -or -not (Get-Module PSReadLine)) { return }

# Same line editing as zsh: Ctrl+A, Ctrl+E, Ctrl+K, Ctrl+U, Ctrl+W.
Set-PSReadLineOption -EditMode Emacs -BellStyle None -HistoryNoDuplicates -PredictionSource History -PredictionViewStyle InlineView
Set-PSReadLineOption -Colors @{
    Command = '#9bb4ce'; Parameter = '#68c7e8'; Operator = '#8d97a6'; String = '#5fc295'; Variable = '#9b8aff'; Number = '#f0b84a'
    Keyword = '#4f8dff'; Type = '#68c7e8'; Member = '#f1f3f5'; Default = '#f1f3f5'; Comment = '#687382'; Error = '#e84438'
    Selection = "`e[48;2;37;52;77m"; InlinePrediction = '#687382'
}
Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
Set-PSReadLineKeyHandler -Key Ctrl+Backspace -Function BackwardKillWord
Set-PSReadLineKeyHandler -Key Ctrl+LeftArrow -Function BackwardWord
Set-PSReadLineKeyHandler -Key Ctrl+RightArrow -Function ForwardWord

$CookPreview = @("--preview=`"$PSScriptRoot\preview.cmd`" {}", '--preview-window=right,52%,border-left,<90(down,48%,border-top)', '--bind=ctrl-/:toggle-preview')
Set-PSReadLineKeyHandler -Key Ctrl+r -Description 'Search history' -ScriptBlock {
    $line = $null; $at = 0
    [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$at)
    $seen = [Collections.Generic.HashSet[string]]::new()
    $all = [Microsoft.PowerShell.PSConsoleReadLine]::GetHistoryItems().CommandLine
    [array]::Reverse($all)
    $pick = $all | Where-Object { $_ -notmatch "`n" -and $seen.Add($_) } | fzf --scheme=history --prompt='History › ' "--query=$line"
    [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt()
    if ($pick) { [Microsoft.PowerShell.PSConsoleReadLine]::Replace(0, $line.Length, $pick) }
}
Set-PSReadLineKeyHandler -Key Ctrl+t -Description 'Insert a path' -ScriptBlock {
    $picks = fd --hidden --exclude .git | fzf --multi --prompt='Files › ' @CookPreview
    [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt()
    if ($picks) { [Microsoft.PowerShell.PSConsoleReadLine]::Insert((@($picks) | ForEach-Object { if ($_ -match "[^\w\\/.:-]") { "'" + $_.Replace("'", "''") + "'" } else { $_ } }) -join ' ') }
}
Set-PSReadLineKeyHandler -Key Alt+c -Description 'Jump to a folder' -ScriptBlock {
    $pick = fd --type directory --hidden --exclude .git | fzf --prompt='Folders › ' @CookPreview
    if ($pick) { Set-Location -LiteralPath $pick }
    [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt()
}

# q follows the last directory. Q leaves the shell in its original folder.
function y {
    $note = New-TemporaryFile
    try {
        yazi @args "--cwd-file=$note"
        $to = Get-Content -LiteralPath $note -Raw
        if ($to -and $to -ne $PWD.Path -and (Test-Path -LiteralPath $to -PathType Container)) { Set-Location -LiteralPath $to }
    } finally { Remove-Item -LiteralPath $note }
}

# The aliases from the Counter's ~/.zshrc. PowerShell keeps some of these names for itself, so clear them first.
foreach ($name in 'ls', 'gc', 'gp', 'gl', 'gps') { Remove-Item "Alias:$name" -Force -ErrorAction SilentlyContinue }
function ls { eza @args }
function ll { eza -lah @args }
function la { eza -a @args }
function lt { eza --tree @args }
function gs { git status @args }
function ga { git add . }
function gc { git commit -m @args }
function gp { git push @args }
function gpl { git pull origin main }
function gps { git push origin @args }
function gb { git branch @args }
function gch { git checkout @args }
function gl { git log --oneline --graph --decorate @args }
function reload { pwsh -NoLogo; exit }   # a fresh shell in place of this one
Set-Alias btop btop4win
Set-Alias vim nvim

Invoke-Expression (& starship init powershell --print-full-init | Out-String)
Invoke-Expression (& zoxide init powershell | Out-String)
