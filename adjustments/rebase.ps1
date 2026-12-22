#requires -Version 7
<#
.SYNOPSIS
Builds mods/my-sheet-side and layouts/my-main.json from Herdr's shipped sheet-side and
main plus sheet-side.patch. What each adjustment does is in SPEC.md, next to this script.

.DESCRIPTION
Without a switch: rebuilds both, checks the mod and only then touches the Herdr home.
-Port:  applies the hunks that fit, writes the others to .rej files next to their files,
        and installs without the check, so the rest can be ported by hand.
-Save:  writes sheet-side.patch from the hand-edited mods/my-sheet-side.
#>
[CmdletBinding(DefaultParameterSetName = "Build")]
param(
  [Parameter(ParameterSetName = "Port")][switch]$Port,
  [Parameter(ParameterSetName = "Save")][switch]$Save
)
$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

$adjustments = $PSScriptRoot
$herdrHome = Split-Path $adjustments
$shippedMod = Join-Path $herdrHome "mods/sheet-side"
$shippedLayout = Join-Path $herdrHome "layouts/main.json"
$liveMod = Join-Path $herdrHome "mods/my-sheet-side"
$liveLayout = Join-Path $herdrHome "layouts/my-main.json"
$patch = Join-Path $adjustments "sheet-side.patch"
$previous = Join-Path $adjustments "previous-build"
$utf8 = [System.Text.UTF8Encoding]::new($false)

function Stop-Rebase([string]$message) {
  [Console]::Error.WriteLine($message)
  exit 1
}

# Native tools report on stderr; with "Stop" PowerShell would turn that into an exception.
function Invoke-Native([string]$exe, [string[]]$arguments) {
  $ErrorActionPreference = "Continue"
  $output = & $exe @arguments 2>&1 | ForEach-Object { "$_" }
  [pscustomobject]@{ Code = $LASTEXITCODE; Output = ($output -join "`n") }
}

# The shipped files are CRLF and git converts line endings on this machine: every git call
# says how, and all diffing happens on LF copies.
function Invoke-Git([string[]]$arguments) {
  Invoke-Native "git" (@("-c", "core.autocrlf=false", "-c", "core.safecrlf=false") + $arguments)
}

# Herdr writes these into every mod folder; they belong to no adjustment.
function Test-Generated([string]$path) {
  $name = Split-Path $path -Leaf
  $name -eq "jsconfig.json" -or $name -like "*.d.ts"
}

function Test-Binary([string]$path) { ([IO.File]::ReadAllBytes($path)) -contains [byte]0 }
function Read-Lf([string]$path) { [IO.File]::ReadAllText($path, $utf8).Replace("`r`n", "`n") }
function Write-Text([string]$path, [string]$text) { [IO.File]::WriteAllText($path, $text, $utf8) }

# Copies each non-generated file of $source into $target, text with LF line endings.
function Copy-Lf([string]$source, [string]$target, [scriptblock]$transform = { param($text) $text }) {
  New-Item -ItemType Directory -Force $target | Out-Null
  foreach ($file in Get-ChildItem $source -Recurse -File) {
    if (Test-Generated $file.FullName) { continue }
    $to = Join-Path $target ([IO.Path]::GetRelativePath($source, $file.FullName))
    New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
    if (Test-Binary $file.FullName) { Copy-Item $file.FullName $to; continue }
    Write-Text $to (& $transform (Read-Lf $file.FullName))
  }
}

# The shipped sheet-side under its new name, LF, with the version it is built for.
function New-Base([string]$target, [string]$version) {
  if (-not (Test-Path $shippedMod)) {
    Stop-Rebase "Herdr no longer ships mods/sheet-side. Port the adjustments by hand (adjustments/SPEC.md)."
  }
  Copy-Lf $shippedMod $target {
    param($text)
    ($text -replace '(\bmod\s*:\s*|"mod"\s*:\s*)"sheet-side"', '$1"my-sheet-side"').Replace("mods/sheet-side/", "mods/my-sheet-side/")
  }
  $manifest = Join-Path $target "mod.json"
  $json = Get-Content $manifest -Raw | ConvertFrom-Json
  $json | Add-Member -Force -NotePropertyName cloned_from -NotePropertyValue ([ordered]@{ name = "sheet-side"; version = $version })
  # ConvertTo-Json writes CRLF on Windows.
  Write-Text $manifest (($json | ConvertTo-Json -Depth 20).Replace("`r`n", "`n") + "`n")
}

# Gives each built file the line endings of its shipped file.
function Restore-Endings([string]$build) {
  foreach ($file in Get-ChildItem $build -Recurse -File) {
    if ((Test-Generated $file.FullName) -or $file.Extension -eq ".rej" -or (Test-Binary $file.FullName)) { continue }
    $shipped = Join-Path $shippedMod ([IO.Path]::GetRelativePath($build, $file.FullName))
    if ((Test-Path $shipped) -and [IO.File]::ReadAllText($shipped, $utf8).Contains("`r`n")) {
      Write-Text $file.FullName ((Read-Lf $file.FullName).Replace("`n", "`r`n"))
    }
  }
}

# The shipped main layout with every sheet-side block on my-sheet-side.
function New-Layout([string]$version) {
  $raw = [IO.File]::ReadAllText($shippedLayout, $utf8)
  $pattern = '("mod"\s*:\s*)"sheet-side"'
  if ([regex]::Matches($raw, $pattern).Count -eq 0) {
    Stop-Rebase "layouts/main.json no longer uses sheet-side. Port the adjustments by hand (adjustments/SPEC.md)."
  }
  $nl = if ($raw.Contains("`r`n")) { "`r`n" } else { "`n" }
  $text = [regex]::Replace($raw, $pattern, '$1"my-sheet-side"')
  $text = ([regex]'^\s*\{').Replace($text, "{$nl  `"cloned_from`": { `"name`": `"main`", `"version`": `"$version`" },", 1)
  $null = $text | ConvertFrom-Json
  $text
}

function Get-Version {
  $result = Invoke-Native "herdr-app" @("--version")
  $version = ($result.Output -split '\s+')[-1]
  if ($result.Code -ne 0 -or $version -notmatch '^\d+(\.\d+)+$') {
    Stop-Rebase "Could not read the Herdr version: $($result.Output)"
  }
  $version
}

if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Stop-Rebase "git is not on PATH." }
$version = Get-Version
$work = Join-Path ([IO.Path]::GetTempPath()) "herdr-rebase-$PID"
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory $work | Out-Null
# Keeps git from treating a repository above the temporary folder as the one to patch.
$env:GIT_CEILING_DIRECTORIES = Split-Path $work

try {
  if ($Save) {
    if (-not (Test-Path $liveMod)) { Stop-Rebase "There is no mods/my-sheet-side to save." }
    $manifest = Get-Content (Join-Path $liveMod "mod.json") -Raw | ConvertFrom-Json
    $built = if ($manifest.PSObject.Properties["cloned_from"]) { $manifest.cloned_from.version } else { $null }
    if ($built -ne $version) {
      Stop-Rebase "mods/my-sheet-side was built for Herdr $built, but $version is running. Run rebase.ps1 (or -Port) first."
    }
    $rejects = @(Get-ChildItem $liveMod -Recurse -File -Filter *.rej)
    if ($rejects) { Stop-Rebase "Port and delete these first:`n$($rejects.FullName -join "`n")" }
    New-Base (Join-Path $work "a") $version
    Copy-Lf $liveMod (Join-Path $work "b")
    $out = Join-Path $work "sheet-side.patch"
    Push-Location $work
    try { $diff = Invoke-Git @("diff", "--no-index", "--no-prefix", "--no-color", "--no-renames", "--output=$out", "a", "b") }
    finally { Pop-Location }
    if ($diff.Code -gt 1) { Stop-Rebase "git diff failed: $($diff.Output)" }
    if (-not (Test-Path $out)) { Write-Text $out "" }
    Copy-Item $out $patch -Force
    Write-Host "Saved sheet-side.patch from mods/my-sheet-side (Herdr $version)."
    exit 0
  }

  $build = Join-Path $work "my-sheet-side"
  New-Base $build $version
  if ((Test-Path $patch) -and (Get-Item $patch).Length -gt 0) {
    Push-Location $build
    try { $applied = Invoke-Git (@("apply", "--whitespace=nowarn") + @(if ($Port) { "--reject" }) + @($patch)) }
    finally { Pop-Location }
    if ($applied.Code -ne 0 -and -not $Port) {
      $files = [regex]::Matches($applied.Output, '(?:patch failed|error): ([^:\s]+)') | ForEach-Object { Split-Path $_.Groups[1].Value -Leaf } | Sort-Object -Unique
      $sections = foreach ($f in $files) {
        Select-String -Path (Join-Path $adjustments "SPEC.md") -SimpleMatch "(``$f``)" | ForEach-Object { $_.Line.TrimStart("# ") }
      }
      Stop-Rebase (@("The patch does not apply to Herdr $version. Nothing was changed.", $applied.Output, "",
        "Affected in adjustments/SPEC.md:") + @($sections | ForEach-Object { "  $_" }) +
        @("", "To port by hand: rebase.ps1 -Port, fix each .rej, delete it, check, then rebase.ps1 -Save.") -join "`n")
    }
  }
  Restore-Endings $build
  $layoutText = New-Layout $version

  if (-not $Port) {
    $check = Invoke-Native "herdr-app" @("check", $build)
    if ($check.Code -ne 0) { Stop-Rebase "herdr-app check failed. Nothing was changed.`n$($check.Output)" }
  }

  if (Test-Path $previous) { Remove-Item $previous -Recurse -Force }
  if (Test-Path $liveMod) { Move-Item $liveMod $previous }
  try { Move-Item $build $liveMod }
  catch {
    if (Test-Path $previous) { Move-Item $previous $liveMod }
    Stop-Rebase "Could not install mods/my-sheet-side, the previous build is back: $_"
  }
  $current = if (Test-Path $liveLayout) { [IO.File]::ReadAllText($liveLayout, $utf8) } else { $null }
  if ($current -ne $layoutText) { Write-Text $liveLayout $layoutText }

  if ($Port) {
    $rejects = @(Get-ChildItem $liveMod -Recurse -File -Filter *.rej)
    Write-Host "Installed for Herdr $version with $($rejects.Count) hunk file(s) to port by hand:"
    $rejects.FullName | ForEach-Object { Write-Host "  $_" }
    Write-Host "Port each one following adjustments/SPEC.md, delete it, run herdr-app check, then rebase.ps1 -Save."
  } else {
    Write-Host "Rebuilt my-sheet-side and my-main for Herdr $version. The replaced build is in adjustments/previous-build."
  }
}
finally {
  if (Test-Path $work) { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
}
