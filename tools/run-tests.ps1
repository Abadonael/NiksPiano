[CmdletBinding()]
param(
    [string]$Godot = 'godot',
    [string[]]$Test,
    [switch]$List
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

$project = Split-Path -Parent $PSScriptRoot
$entryPoints = @(Get-ChildItem -LiteralPath (Join-Path $project 'tests') -File -Filter '*.gd' |
    Where-Object {
        $declaration = Select-String -LiteralPath $_.FullName -Pattern '^extends[ \t]+' -CaseSensitive -List
        $declaration.Line -cmatch '^extends[ \t]+(SceneTree|MainLoop)[ \t]*(#.*)?$'
    } | Sort-Object Name)

if ($entryPoints.Count -eq 0) {
    throw 'No runnable Godot tests were found.'
}
foreach ($name in $Test) {
    if ($name -notin $entryPoints.BaseName) {
        throw "'$name' is not a runnable Godot test. Use -List to see test names."
    }
}
if ($Test) {
    $entryPoints = @($entryPoints | Where-Object { $_.BaseName -in $Test })
}
if ($List) {
    $entryPoints.BaseName
    return
}

$engine = (Get-Command -Name $Godot -CommandType Application | Select-Object -First 1).Source
$failures = 0
foreach ($entry in $entryPoints) {
    Write-Host "`n## $($entry.BaseName)"
    & $engine --headless --path $project --script "res://tests/$($entry.Name)"
    if ($LASTEXITCODE -ne 0) {
        $failures++
    }
}
Write-Host "`n$($entryPoints.Count) tests run, $failures failed."
exit [int]($failures -gt 0)
