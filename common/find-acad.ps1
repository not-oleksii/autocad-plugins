# Prints the folder of the AutoCAD that builds and tests the plugins: $env:PLUGINS_ACAD if it is
# set, otherwise the newest "AutoCAD 20NN" from 2024 on under Program Files\Autodesk that has the
# console accoreconsole.exe. The plugins run in AutoCAD 2024 and newer; what a newer one writes
# (DWG 2018 files, the CUIX ribbon) opens in 2024 too.
#   $acad = & (Join-Path $PSScriptRoot '..\common\find-acad.ps1')
if ($env:PLUGINS_ACAD) {
    if (-not (Test-Path (Join-Path $env:PLUGINS_ACAD 'accoreconsole.exe'))) { throw "PLUGINS_ACAD=$env:PLUGINS_ACAD has no accoreconsole.exe" }
    return $env:PLUGINS_ACAD
}
$found = Get-ChildItem (Join-Path $env:ProgramFiles 'Autodesk') -Directory -Filter 'AutoCAD 20*' -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^AutoCAD (20\d\d)$' -and [int]$Matches[1] -ge 2024 -and (Test-Path (Join-Path $_.FullName 'accoreconsole.exe')) } |
    Sort-Object Name -Descending | Select-Object -First 1
if (-not $found) { throw 'No AutoCAD 2024 or newer found in Program Files\Autodesk (or set PLUGINS_ACAD to its folder)' }
$found.FullName
